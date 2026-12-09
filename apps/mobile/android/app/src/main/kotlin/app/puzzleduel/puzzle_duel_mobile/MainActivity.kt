package app.puzzleduel.puzzle_duel_mobile

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.content.FileProvider
import java.io.File
import java.util.UUID
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.charset.StandardCharsets
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.MessageDigest
import java.security.Signature
import java.security.spec.ECGenParameterSpec
import java.util.Locale

/**
 * Account- and server-origin-scoped, non-exportable AndroidKeyStore P-256 key.
 * Matches the iOS Secure Enclave / server's UTF-8 newline-delimited ECDSA
 * SHA-256 protocol. Never returns private-key material to Dart.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "pzd/device_signing"
    private val hexUuid = Regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$")
    private val allowedOrigin = Regex("^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?$")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pzd/challenge_share")
            .setMethodCallHandler { call, result ->
                if (call.method != "sharePng") {
                    result.notImplemented()
                } else {
                    try {
                        val png = call.argument<ByteArray>("png")
                            ?: throw IllegalArgumentException("png")
                        val text = call.argument<String>("text") ?: ""
                        require(png.size in 8..(12 * 1024 * 1024) && text.length <= 300)
                        val directory = File(cacheDir, "challenge_share").apply { mkdirs() }
                        val expired = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
                        directory.listFiles()?.forEach { f ->
                            if (f.isFile && f.lastModified() < expired) f.delete()
                        }
                        val file = File(directory, "PuzzleDuel-${UUID.randomUUID()}.png")
                        file.writeBytes(png)
                        val uri = FileProvider.getUriForFile(this, "$packageName.challenge_share", file)
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "image/png"
                            putExtra(Intent.EXTRA_STREAM, uri)
                            putExtra(Intent.EXTRA_TEXT, text)
                            clipData = ClipData.newRawUri("Puzzle Duel", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(send, null))
                        result.success(null) // Opening chooser is not proof of sharing.
                    } catch (_: Exception) {
                        result.error("SHARE_FAILED", null, null)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pzd/gameplay2_haptics")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "prepare" -> result.success(hapticStatus(played = false))
                        "play" -> result.success(playGameplay2Haptics(call))
                        "cancel", "dispose" -> {
                            gameplay2Vibrator().cancel()
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.success(mapOf("supported" to false, "played" to false))
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    val playerId = requiredUuid(call, "playerId")
                    val origin = requiredOrigin(call)
                    val keyPair = loadOrCreateKey(playerId, origin)
                    when (call.method) {
                        "registerProof" -> {
                            val sessionId = requiredUuid(call, "sessionId")
                            val spki = keyPair.public.encoded
                            val keyHash = sha256(spki)
                            val payload = listOf(
                                "PZD-REGISTER-DEVICE-V1", playerId, sessionId, keyHash
                            ).joinToString("\n")
                            result.success(mapOf(
                                "spkiBase64Url" to b64(spki),
                                "signatureBase64Url" to sign(payload, keyPair.private)
                            ))
                        }
                        "signRecovery" -> {
                            val seriesId = requiredUuid(call, "seriesId")
                            val sessionId = requiredUuid(call, "newSessionId")
                            val credentialId = requiredUuid(call, "deviceCredentialId")
                            val challengeId = requiredUuid(call, "challengeId")
                            val nonce = call.argument<String>("nonce")
                                ?.takeIf { it.matches(Regex("^[A-Za-z0-9_-]{43}$")) }
                                ?: throw IllegalArgumentException("nonce")
                            val generation = call.argument<Number>("expectedWriterGeneration")
                                ?.toLong()?.takeIf { it >= 1 }
                                ?: throw IllegalArgumentException("generation")
                            val expiry = call.argument<Number>("expiresAtMs")
                                ?.toLong()?.takeIf { it > 0 }
                                ?: throw IllegalArgumentException("expiry")
                            val payload = listOf(
                                "PZD-RECOVER-WRITER-V1", playerId, seriesId, sessionId,
                                credentialId, challengeId, nonce, generation.toString(),
                                expiry.toString()
                            ).joinToString("\n")
                            result.success(sign(payload, keyPair.private))
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("DEVICE_SIGNING_UNAVAILABLE",
                        "Secure device signing is unavailable", null)
                }
            }
    }

    private fun requiredUuid(call: MethodCall, name: String): String =
        call.argument<String>(name)?.takeIf { hexUuid.matches(it) }
            ?.lowercase(Locale.ROOT) ?: throw IllegalArgumentException(name)

    private fun requiredOrigin(call: MethodCall): String {
        val origin = call.argument<String>("origin")
            ?: throw IllegalArgumentException("origin")
        // Android recovery deliberately supports staging HTTPS only; no
        // untrusted paths, user-info, query, fragments or cleartext.
        if (!allowedOrigin.matches(origin)) throw IllegalArgumentException("origin")
        return origin
    }

    private fun loadOrCreateKey(playerId: String, origin: String): java.security.KeyPair {
        val scope = sha256((origin + "|" + playerId).toByteArray(StandardCharsets.UTF_8))
        val alias = "pzd.securedevice." + scope
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getEntry(alias, null)
        if (existing is KeyStore.PrivateKeyEntry) {
            return java.security.KeyPair(existing.certificate.publicKey, existing.privateKey)
        }
        // Key stays inside AndroidKeyStore; do not downgrade to a normal
        // software-generated, exportable private key on an unavailable keystore.
        val generator = KeyPairGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore"
        )
        generator.initialize(
            KeyGenParameterSpec.Builder(alias,
                KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY)
                .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                .setDigests(KeyProperties.DIGEST_SHA256)
                .setUserAuthenticationRequired(false)
                .build()
        )
        return generator.generateKeyPair()
    }

    @Suppress("DEPRECATION")
    private fun gameplay2Vibrator(): Vibrator {
        return if (Build.VERSION.SDK_INT >= 31) {
            getSystemService(VibratorManager::class.java).defaultVibrator
        } else {
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
    }

    private fun hapticStatus(played: Boolean): Map<String, Any> {
        val vibrator = gameplay2Vibrator()
        val amplitude = Build.VERSION.SDK_INT >= 26 && vibrator.hasAmplitudeControl()
        return mapOf(
            "supported" to vibrator.hasVibrator(),
            "played" to played,
            "amplitudeControl" to amplitude
        )
    }

    @Suppress("DEPRECATION")
    private fun playGameplay2Haptics(call: MethodCall): Map<String, Any> {
        val vibrator = gameplay2Vibrator()
        if (!vibrator.hasVibrator()) return hapticStatus(played = false)
        vibrator.cancel()
        val pulses = call.argument<List<*>>("pulses").orEmpty()
        val steps = ArrayList<Pair<Long, Int>>()
        var cursor = 0
        for (raw in pulses) {
            val map = raw as? Map<*, *> ?: continue
            val onset = (map["onsetMs"] as? Number)?.toInt() ?: 0
            val intensity = ((map["intensity"] as? Number)?.toDouble() ?: 0.0)
                .coerceIn(0.0, 1.0)
            val delay = (onset - cursor).coerceAtLeast(0)
            val duration = (14 + (intensity * 12).toInt()).coerceIn(12, 28)
            if (delay > 0) steps.add(delay.toLong() to 0)
            val amplitude = (intensity * 255).toInt().coerceIn(1, 255)
            steps.add(duration.toLong() to amplitude)
            cursor = onset + duration
        }
        if (steps.isEmpty()) return hapticStatus(played = false)
        if (Build.VERSION.SDK_INT >= 26) {
            val timings = steps.map { it.first }.toLongArray()
            val effect = if (vibrator.hasAmplitudeControl()) {
                VibrationEffect.createWaveform(
                    timings,
                    steps.map { it.second }.toIntArray(),
                    -1
                )
            } else {
                VibrationEffect.createWaveform(timings, -1)
            }
            vibrator.vibrate(effect)
        } else {
            val pulse = steps.filter { it.second > 0 }.maxOfOrNull { it.first } ?: 16L
            vibrator.vibrate(pulse.coerceAtMost(28))
        }
        return hapticStatus(played = true)
    }

    private fun sign(message: String, key: java.security.PrivateKey): String =
        b64(Signature.getInstance("SHA256withECDSA").run {
            initSign(key)
            update(message.toByteArray(StandardCharsets.UTF_8))
            sign() // ASN.1 DER ECDSA, identical wire format to iOS.
        })

    private fun sha256(data: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(data)
            .joinToString("") { "%02x".format(it.toInt() and 0xff) }

    private fun b64(data: ByteArray): String =
        Base64.encodeToString(data, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
}

/** Separate provider authority and class avoid manifest merge collisions. */
class PzdShareFileProvider : FileProvider()
