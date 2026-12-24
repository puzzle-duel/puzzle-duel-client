import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// The only module that knows Google Mobile Ads types.
abstract interface class PzdBannerHandle {
  int get width;
  int get height;
  Widget view();
  void dispose();
}

abstract interface class PzdInterstitialHandle {
  Future<void> show({required VoidCallback onShown});
  void dispose();
}

abstract interface class PzdNativeHandle {
  double get height;
  Widget view();
  void dispose();
}

abstract interface class PzdAdSdk {
  Future<bool> gatherConsent(bool Function() safeToPresent);
  Future<bool> privacyOptionsRequired();
  Future<bool> showPrivacyOptions();
  Future<void> initialize();
  Future<PzdBannerHandle?> loadBanner({
    required String unitId,
    required int width,
    required bool rectangle,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  });
  Future<PzdInterstitialHandle?> loadInterstitial(String unitId);
  Future<PzdNativeHandle?> loadNative({
    required String unitId,
    required String attributionLabel,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  });
}

/// Registered on iOS and Android. The platform factory renders the NativeAd.
const String pzdHomeNativeFactoryId = 'homeNative';
const double pzdHomeNativeAdHeight = 312;

final class GooglePzdAdSdk implements PzdAdSdk {
  @override
  Future<bool> gatherConsent(bool Function() safeToPresent) async {
    final update = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () {
        if (!update.isCompleted) update.complete(true);
      },
      (_) {
        if (!update.isCompleted) update.complete(false);
      },
    );
    final updated = await update.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => false,
    );
    if (!safeToPresent()) return false;
    if (updated &&
        await ConsentInformation.instance.getConsentStatus() ==
            ConsentStatus.required) {
      // Load and show separately: a delayed consent load must not open over
      // a game the player started while the SDK was fetching the form.
      final loaded = Completer<ConsentForm?>();
      ConsentForm.loadConsentForm(
        (form) {
          if (loaded.isCompleted) {
            unawaited(form.dispose());
          } else {
            loaded.complete(form);
          }
        },
        (_) {
          if (!loaded.isCompleted) loaded.complete(null);
        },
      );
      final form = await loaded.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          if (!loaded.isCompleted) loaded.complete(null);
          return null;
        },
      );
      if (form == null) return false;
      if (!safeToPresent()) {
        await form.dispose();
        return false;
      }
      try {
        final dismissed = Completer<void>();
        form.show((_) {
          if (!dismissed.isCompleted) dismissed.complete();
        });
        // Do not re-present a consent form while a displayed form is open.
        await dismissed.future;
      } finally {
        await form.dispose();
      }
    }
    return ConsentInformation.instance.canRequestAds();
  }

  @override
  Future<bool> privacyOptionsRequired() async =>
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
      PrivacyOptionsRequirementStatus.required;

  @override
  Future<bool> showPrivacyOptions() async {
    final form = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) {
      if (!form.isCompleted) form.complete();
    });
    await form.future;
    return ConsentInformation.instance.canRequestAds();
  }

  @override
  Future<void> initialize() async {
    await MobileAds.instance.initialize();
  }

  @override
  Future<PzdBannerHandle?> loadBanner({
    required String unitId,
    required int width,
    required bool rectangle,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  }) async {
    // Retain the compact anchored size approved by the product owner.
    // Large anchored is a different, potentially taller creative format.
    final size = rectangle
        ? AdSize.mediumRectangle
        // ignore: deprecated_member_use
        : await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !canLoad()) return null;
    final result = Completer<PzdBannerHandle?>();
    final banner = BannerAd(
      adUnitId: unitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!result.isCompleted) {
            result.complete(_GoogleBanner(ad as BannerAd));
          }
        },
        onAdFailedToLoad: (ad, _) {
          if (!result.isCompleted) result.complete(null);
        },
        onAdImpression: (_) => onImpression(),
      ),
    );
    try {
      if (!canLoad()) {
        await banner.dispose();
        return null;
      }
      await banner.load();
      final handle = await result.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          if (!result.isCompleted) result.complete(null);
          return null;
        },
      );
      if (handle == null) await banner.dispose();
      return handle;
    } catch (_) {
      if (!result.isCompleted) result.complete(null);
      await banner.dispose();
      return null;
    }
  }

  @override
  Future<PzdInterstitialHandle?> loadInterstitial(String unitId) async {
    final result = Completer<PzdInterstitialHandle?>();
    await InterstitialAd.load(
      adUnitId: unitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (result.isCompleted) {
            unawaited(ad.dispose());
          } else {
            result.complete(_GoogleInterstitial(ad));
          }
        },
        onAdFailedToLoad: (_) {
          if (!result.isCompleted) result.complete(null);
        },
      ),
    );
    return result.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () {
        if (!result.isCompleted) result.complete(null);
        return null;
      },
    );
  }

  @override
  Future<PzdNativeHandle?> loadNative({
    required String unitId,
    required String attributionLabel,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  }) async {
    if (!canLoad()) return null;
    final result = Completer<PzdNativeHandle?>();
    late final NativeAd ad;
    ad = NativeAd(
      adUnitId: unitId,
      factoryId: pzdHomeNativeFactoryId,
      request: const AdRequest(),
      customOptions: <String, Object>{'label': attributionLabel},
      listener: NativeAdListener(
        onAdLoaded: (loaded) {
          if (!result.isCompleted) {
            result.complete(_GoogleNative(loaded as NativeAd));
          } else {
            unawaited(loaded.dispose());
          }
        },
        onAdFailedToLoad: (failed, _) {
          unawaited(failed.dispose());
          if (!result.isCompleted) result.complete(null);
        },
        onAdImpression: (_) => onImpression(),
      ),
    );
    try {
      if (!canLoad()) {
        await ad.dispose();
        return null;
      }
      await ad.load();
      final handle = await result.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          if (!result.isCompleted) result.complete(null);
          return null;
        },
      );
      if (handle == null) await ad.dispose();
      return handle;
    } catch (_) {
      if (!result.isCompleted) result.complete(null);
      await ad.dispose();
      return null;
    }
  }
}

final class _GoogleBanner implements PzdBannerHandle {
  _GoogleBanner(this.ad);
  final BannerAd ad;
  @override
  int get width => ad.size.width;
  @override
  int get height => ad.size.height;
  @override
  Widget view() => AdWidget(ad: ad);
  @override
  void dispose() {
    unawaited(ad.dispose());
  }
}

final class _GoogleNative implements PzdNativeHandle {
  _GoogleNative(this.ad);
  final NativeAd ad;
  var _disposed = false;

  @override
  double get height => pzdHomeNativeAdHeight;

  @override
  Widget view() => AdWidget(ad: ad);

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(ad.dispose());
  }
}

final class _GoogleInterstitial implements PzdInterstitialHandle {
  _GoogleInterstitial(this.ad);
  final InterstitialAd ad;
  bool _disposed = false;
  @override
  Future<void> show({required VoidCallback onShown}) async {
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (_) {
        if (!done.isCompleted) onShown();
      },
      onAdDismissedFullScreenContent: (_) {
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (_, _) {
        if (!done.isCompleted) done.complete();
      },
    );
    try {
      await ad.show();
      await done.future;
    } catch (_) {
      if (!done.isCompleted) done.complete();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(ad.dispose());
  }
}
