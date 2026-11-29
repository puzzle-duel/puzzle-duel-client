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
  });
  Future<PzdInterstitialHandle?> loadInterstitial(String unitId);
}

final class GooglePzdAdSdk implements PzdAdSdk {
  @override
  Future<bool> gatherConsent(bool Function() safeToPresent) async {
    final update = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () { if (!update.isCompleted) update.complete(true); },
      (_) { if (!update.isCompleted) update.complete(false); },
    );
    final updated = await update.future.timeout(
      const Duration(seconds: 15), onTimeout: () => false,
    );
    if (!safeToPresent()) return false;
    if (updated) {
      final form = Completer<void>();
      ConsentForm.loadAndShowConsentFormIfRequired((_) {
        if (!form.isCompleted) form.complete();
      });
      // A displayed UMP form is controlled by the SDK; never time out and
      // start another form over it.
      await form.future;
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
    ConsentForm.showPrivacyOptionsForm((_) {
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
  }) async {
    final size = rectangle
        ? AdSize.mediumRectangle
        : await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null) return null;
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
  void dispose() { unawaited(ad.dispose()); }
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
