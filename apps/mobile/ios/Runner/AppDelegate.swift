import Flutter
import UIKit
import Security
import CryptoKit
import CoreHaptics

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    FLTGoogleMobileAdsPlugin.registerNativeAdFactory(
      engineBridge.pluginRegistry,
      factoryId: "homeNative",
      nativeAdFactory: PzdHomeNativeAdFactory()
    )
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PzdChallengeShare") {
      PzdChallengeShare.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PzdDeviceSigning") {
      PzdDeviceSigning.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PzdGameplay2Haptics") {
      PzdGameplay2Haptics.register(with: registrar)
    }
  }
}

/**
 * Account- and origin-scoped, on-device P-256 signing.
 * Keys are Secure Enclave protected, non-exportable, and this-device-only.
 * No raw signing key or session secret crosses the Flutter channel.
 */
final class PzdDeviceSigning: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "pzd/device_signing",
      binaryMessenger: registrar.messenger()
    )
    let instance = PzdDeviceSigning()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let arguments = call.arguments as? [String: Any],
          let playerId = arguments["playerId"] as? String,
          let origin = arguments["origin"] as? String,
          !playerId.isEmpty, !origin.isEmpty else {
      result(FlutterError(code: "INVALID_ARGUMENT", message: nil, details: nil))
      return
    }

    do {
      let privateKey = try key(for: playerId, origin: origin)
      switch call.method {
      case "registerProof":
        guard let sessionId = arguments["sessionId"] as? String else {
          throw DeviceSigningError.invalidArgument
        }
        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
          throw DeviceSigningError.keyUnavailable
        }
        var error: Unmanaged<CFError>?
        guard let x963 = SecKeyCopyExternalRepresentation(publicKey, &error) as Data? else {
          throw DeviceSigningError.keyUnavailable
        }
        // P-256 SPKI DER prefix (id-ecPublicKey + prime256v1 + BIT STRING).
        let prefix = Data([
          0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2a, 0x86,
          0x48, 0xce, 0x3d, 0x02, 0x01, 0x06, 0x08, 0x2a,
          0x86, 0x48, 0xce, 0x3d, 0x03, 0x01, 0x07, 0x03,
          0x42, 0x00
        ])
        guard x963.count == 65, x963.first == 0x04 else {
          throw DeviceSigningError.keyUnavailable
        }
        let spki = prefix + x963
        let keyHash = SHA256.hash(data: spki).map {
          String(format: "%02x", $0)
        }.joined()
        let message = [
          "PZD-REGISTER-DEVICE-V1",
          playerId.lowercased(),
          sessionId.lowercased(),
          keyHash
        ].joined(separator: "\n")
        result([
          "spkiBase64Url": base64Url(spki),
          "signatureBase64Url": base64Url(try sign(message, with: privateKey))
        ])
      case "signRecovery":
        guard let seriesId = arguments["seriesId"] as? String,
              let sessionId = arguments["newSessionId"] as? String,
              let deviceCredentialId = arguments["deviceCredentialId"] as? String,
              let challengeId = arguments["challengeId"] as? String,
              let nonce = arguments["nonce"] as? String,
              let generation = arguments["expectedWriterGeneration"] as? Int,
              let expiresAtMs = arguments["expiresAtMs"] as? Int else {
          throw DeviceSigningError.invalidArgument
        }
        let message = [
          "PZD-RECOVER-WRITER-V1",
          playerId.lowercased(),
          seriesId.lowercased(),
          sessionId.lowercased(),
          deviceCredentialId.lowercased(),
          challengeId.lowercased(),
          nonce,
          String(generation),
          String(expiresAtMs)
        ].joined(separator: "\n")
        result(base64Url(try sign(message, with: privateKey)))
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(
        code: "DEVICE_SIGNING_UNAVAILABLE",
        message: "Secure device signing is unavailable",
        details: nil
      ))
    }
  }

  private enum DeviceSigningError: Error {
    case invalidArgument
    case keyUnavailable
  }

  private func base64Url(_ value: Data) -> String {
    value.base64EncodedString()
      .replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_")
      .replacingOccurrences(of: "=", with: "")
  }

  private func sign(_ message: String, with key: SecKey) throws -> Data {
    var error: Unmanaged<CFError>?
    guard let signature = SecKeyCreateSignature(
      key,
      .ecdsaSignatureMessageX962SHA256,
      Data(message.utf8) as CFData,
      &error
    ) as Data? else {
      throw DeviceSigningError.keyUnavailable
    }
    return signature // Native ASN.1 DER; server verifies SHA-256 ECDSA DER.
  }

  private func key(for playerId: String, origin: String) throws -> SecKey {
    let scope = SHA256.hash(data: Data((origin + "|" + playerId).utf8))
      .map { String(format: "%02x", $0) }.joined()
    let tag = Data(("pzd.securedevice." + scope).utf8)
    let lookup: [String: Any] = [
      kSecClass as String: kSecClassKey,
      kSecAttrApplicationTag as String: tag,
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecReturnRef as String: true
    ]
    var existing: CFTypeRef?
    let status = SecItemCopyMatching(lookup as CFDictionary, &existing)
    if status == errSecSuccess, let found = existing {
      return (found as! SecKey)
    }
    guard status == errSecItemNotFound else {
      throw DeviceSigningError.keyUnavailable
    }

    var accessError: Unmanaged<CFError>?
    guard let access = SecAccessControlCreateWithFlags(
      kCFAllocatorDefault,
      kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      .privateKeyUsage,
      &accessError
    ) else {
      throw DeviceSigningError.keyUnavailable
    }
    let attrs: [String: Any] = [
      kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
      kSecAttrKeySizeInBits as String: 256,
      kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
      kSecPrivateKeyAttrs as String: [
        kSecAttrIsPermanent as String: true,
        kSecAttrApplicationTag as String: tag,
        kSecAttrAccessControl as String: access
      ]
    ]
    var createError: Unmanaged<CFError>?
    guard let created = SecKeyCreateRandomKey(attrs as CFDictionary, &createError) else {
      // Fail closed: never substitute an exportable key on physical devices.
      throw DeviceSigningError.keyUnavailable
    }
    return created
  }
}

/** Image-only native sharing. No file or account identifier crosses this channel. */
final class PzdChallengeShare: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "pzd/challenge_share", binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(PzdChallengeShare(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "sharePng" else { result(FlutterMethodNotImplemented); return }
    guard let args = call.arguments as? [String: Any],
          let bytes = args["png"] as? FlutterStandardTypedData,
          bytes.data.count <= 12 * 1024 * 1024,
          UIImage(data: bytes.data) != nil,
          let text = args["text"] as? String, text.count <= 300 else {
      result(FlutterError(code: "INVALID_SHARE", message: nil, details: nil))
      return
    }
    DispatchQueue.main.async {
      let root = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .filter { $0.activationState == .foregroundActive }
        .flatMap { $0.windows }.first(where: { $0.isKeyWindow })?.rootViewController
      guard var presenter = root else {
        result(FlutterError(code: "SHARE_UNAVAILABLE", message: nil, details: nil))
        return
      }
      while let next = presenter.presentedViewController { presenter = next }
      guard !(presenter is UIActivityViewController) else {
        result(FlutterError(code: "SHARE_BUSY", message: nil, details: nil))
        return
      }
      let directory = FileManager.default.temporaryDirectory.appendingPathComponent("challenge_share", isDirectory: true)
      let file = directory.appendingPathComponent("PuzzleDuel-\(UUID().uuidString).png")
      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let old = (try? FileManager.default.contentsOfDirectory(at: directory,
          includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for item in old {
          if let date = try? item.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
             date < Date().addingTimeInterval(-86400) {
            try? FileManager.default.removeItem(at: item)
          }
        }
        try bytes.data.write(to: file, options: .atomic)
      } catch {
        result(FlutterError(code: "SHARE_FILE_FAILED", message: nil, details: nil))
        return
      }
      let sheet = UIActivityViewController(activityItems: [file, text], applicationActivities: nil)
      if let popover = sheet.popoverPresentationController {
        popover.sourceView = presenter.view
        popover.sourceRect = CGRect(x: presenter.view.bounds.midX,
          y: presenter.view.bounds.midY, width: 1, height: 1)
        popover.permittedArrowDirections = []
      }
      sheet.completionWithItemsHandler = { _, _, _, error in
        if error != nil {
          result(FlutterError(code: "SHARE_FAILED", message: nil, details: nil))
        } else { result(nil) }
      }
      presenter.present(sheet, animated: true)
    }
  }
}

/// Gameplay 2.0 haptics. One Core Haptics engine for transient and continuous events.
/// Failures stay on this channel and never affect placements or scoring.
final class PzdGameplay2Haptics: NSObject, FlutterPlugin {
  private let engineLock = NSRecursiveLock()
  private var engine: CHHapticEngine?
  private var player: CHHapticPatternPlayer?
  private var started = false

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "pzd/gameplay2_haptics",
      binaryMessenger: registrar.messenger()
    )
    let instance = PzdGameplay2Haptics()
    registrar.addMethodCallDelegate(instance, channel: channel)
    instance.observeLifecycle()
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "prepare":
      let supported = startEngine()
      result(["supported": supported, "played": false])
    case "play":
      let args = call.arguments as? [String: Any] ?? [:]
      let events = args["events"] as? [[String: Any]] ?? []
      let played = events.isEmpty
        ? play(pulses: args["pulses"] as? [[String: Any]] ?? [])
        : play(events: events)
      let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
      result(["supported": supported, "played": played])
    case "cancel", "dispose":
      stopPlayer()
      if call.method == "dispose" { stopEngine() }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func observeLifecycle() {
    let center = NotificationCenter.default
    center.addObserver(
      self,
      selector: #selector(backgrounded),
      name: UIApplication.didEnterBackgroundNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(foregrounded),
      name: UIApplication.willEnterForegroundNotification,
      object: nil
    )
  }

  @objc private func backgrounded() {
    stopPlayer()
    stopEngine()
  }

  @objc private func foregrounded() {
    if started { _ = startEngine() }
  }

  private func startEngine() -> Bool {
    guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
      return false
    }
    engineLock.lock()
    defer { engineLock.unlock() }
    do {
      if engine == nil {
        let created = try CHHapticEngine()
        created.isAutoShutdownEnabled = false
        created.resetHandler = { [weak self] in
          guard let self else { return }
          self.engineLock.lock()
          defer { self.engineLock.unlock() }
          try? self.engine?.start()
        }
        created.stoppedHandler = { [weak self] _ in
          self?.player = nil
        }
        engine = created
      }
      try engine?.start()
      started = true
      return true
    } catch {
      engine = nil
      started = false
      return false
    }
  }

  private func clampUnit(_ value: Float) -> Float {
    min(1, max(0, value))
  }

  private func play(pulses: [[String: Any]]) -> Bool {
    let events: [[String: Any]] = pulses.map { pulse in
      [
        "kind": "transient",
        "onsetMs": pulse["onsetMs"] ?? 0,
        "intensity": pulse["intensity"] ?? 0,
        "sharpness": pulse["sharpness"] ?? 0
      ]
    }
    return play(events: events)
  }

  private func play(events rawEvents: [[String: Any]]) -> Bool {
    guard startEngine(), let engine else { return false }
    stopPlayer()
    var events: [CHHapticEvent] = []
    var curves: [CHHapticParameterCurve] = []
    for raw in rawEvents {
      let kind = raw["kind"] as? String ?? "transient"
      let onset = max(0, (raw["onsetMs"] as? NSNumber)?.doubleValue ?? 0) / 1000
      if onset >= 0.75 { continue }
      let intensity = clampUnit((raw["intensity"] as? NSNumber)?.floatValue ?? 0)
      let sharpness = clampUnit((raw["sharpness"] as? NSNumber)?.floatValue ?? 0)
      if kind == "continuous" {
        let requested = (raw["durationMs"] as? NSNumber)?.doubleValue ?? 0
        let duration = min(0.75 - onset, max(0.02, requested / 1000))
        events.append(
          CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: onset,
            duration: duration
          )
        )
        if let envelope = raw["envelope"] as? [[String: Any]] {
          var intensityPoints: [CHHapticParameterCurve.ControlPoint] = []
          var sharpnessPoints: [CHHapticParameterCurve.ControlPoint] = []
          var last = -0.001
          for point in envelope {
            let rel = max(0, (point["timeMs"] as? NSNumber)?.doubleValue ?? 0) / 1000
            if rel <= last { continue }
            last = rel
            intensityPoints.append(
              CHHapticParameterCurve.ControlPoint(
                relativeTime: rel,
                value: clampUnit((point["intensity"] as? NSNumber)?.floatValue ?? 0)
              )
            )
            sharpnessPoints.append(
              CHHapticParameterCurve.ControlPoint(
                relativeTime: rel,
                value: clampUnit((point["sharpness"] as? NSNumber)?.floatValue ?? 0)
              )
            )
          }
          if intensityPoints.count >= 2 {
            curves.append(
              CHHapticParameterCurve(
                parameterID: .hapticIntensityControl,
                controlPoints: intensityPoints,
                relativeTime: onset
              )
            )
            curves.append(
              CHHapticParameterCurve(
                parameterID: .hapticSharpnessControl,
                controlPoints: sharpnessPoints,
                relativeTime: onset
              )
            )
          }
        }
      } else {
        events.append(
          CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
              CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
              CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: onset
          )
        )
      }
    }
    guard !events.isEmpty else { return false }
    do {
      let pattern = try CHHapticPattern(events: events, parameterCurves: curves)
      let next = try engine.makePlayer(with: pattern)
      try next.start(atTime: CHHapticTimeImmediate)
      player = next
      return true
    } catch {
      return false
    }
  }

  private func stopPlayer() {
    try? player?.stop(atTime: CHHapticTimeImmediate)
    player = nil
  }

  private func stopEngine() {
    engineLock.lock()
    engine?.stop(completionHandler: nil)
    engine = nil
    started = false
    engineLock.unlock()
  }
}
