import Flutter
import GoogleMobileAds
import UIKit
import google_mobile_ads

/// Renders a real NativeAd into the Home card. This is not a banner mock.
final class PzdHomeNativeAdFactory: NSObject, FLTNativeAdFactory {
  func createNativeAd(
    _ nativeAd: GoogleMobileAds.NativeAd,
    customOptions: [AnyHashable: Any]? = nil
  ) -> GoogleMobileAds.NativeAdView? {
    let labelText = (customOptions?["label"] as? String)?.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    let attribution = (labelText?.isEmpty == false) ? labelText! : "Advertisement"

    let adView = GoogleMobileAds.NativeAdView(frame: .zero)
    adView.backgroundColor = UIColor(red: 21 / 255, green: 32 / 255, blue: 56 / 255, alpha: 1)
    adView.layer.cornerRadius = 22
    adView.clipsToBounds = true

    let attributionLabel = UILabel()
    attributionLabel.text = attribution
    attributionLabel.font = .systemFont(ofSize: 11, weight: .semibold)
    attributionLabel.textColor = UIColor(red: 168 / 255, green: 182 / 255, blue: 212 / 255, alpha: 1)
    attributionLabel.translatesAutoresizingMaskIntoConstraints = false

    let mediaView = GoogleMobileAds.MediaView()
    mediaView.translatesAutoresizingMaskIntoConstraints = false
    mediaView.mediaContent = nativeAd.mediaContent
    mediaView.clipsToBounds = true
    mediaView.layer.cornerRadius = 12
    adView.mediaView = mediaView

    let iconView = UIImageView()
    iconView.translatesAutoresizingMaskIntoConstraints = false
    iconView.contentMode = .scaleAspectFill
    iconView.clipsToBounds = true
    iconView.layer.cornerRadius = 8
    iconView.image = nativeAd.icon?.image
    iconView.isHidden = nativeAd.icon == nil
    adView.iconView = iconView

    let headline = UILabel()
    headline.translatesAutoresizingMaskIntoConstraints = false
    headline.font = .systemFont(ofSize: 16, weight: .bold)
    headline.textColor = UIColor(red: 242 / 255, green: 246 / 255, blue: 255 / 255, alpha: 1)
    headline.numberOfLines = 2
    headline.text = nativeAd.headline
    adView.headlineView = headline

    let cta = UIButton(type: .system)
    cta.translatesAutoresizingMaskIntoConstraints = false
    cta.setTitle(nativeAd.callToAction, for: .normal)
    cta.setTitleColor(UIColor(red: 7 / 255, green: 11 / 255, blue: 20 / 255, alpha: 1), for: .normal)
    cta.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
    cta.backgroundColor = UIColor(red: 92 / 255, green: 225 / 255, blue: 230 / 255, alpha: 1)
    cta.layer.cornerRadius = 10
    cta.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
    cta.isHidden = nativeAd.callToAction == nil
    cta.isUserInteractionEnabled = false
    adView.callToActionView = cta

    adView.addSubview(attributionLabel)
    adView.addSubview(mediaView)
    adView.addSubview(iconView)
    adView.addSubview(headline)
    adView.addSubview(cta)

    NSLayoutConstraint.activate([
      attributionLabel.topAnchor.constraint(equalTo: adView.topAnchor, constant: 10),
      attributionLabel.leadingAnchor.constraint(equalTo: adView.leadingAnchor, constant: 12),
      attributionLabel.trailingAnchor.constraint(lessThanOrEqualTo: adView.trailingAnchor, constant: -36),

      mediaView.topAnchor.constraint(equalTo: attributionLabel.bottomAnchor, constant: 8),
      mediaView.leadingAnchor.constraint(equalTo: adView.leadingAnchor, constant: 12),
      mediaView.trailingAnchor.constraint(equalTo: adView.trailingAnchor, constant: -12),
      mediaView.heightAnchor.constraint(equalToConstant: 160),

      iconView.topAnchor.constraint(equalTo: mediaView.bottomAnchor, constant: 10),
      iconView.leadingAnchor.constraint(equalTo: adView.leadingAnchor, constant: 12),
      iconView.widthAnchor.constraint(equalToConstant: 40),
      iconView.heightAnchor.constraint(equalToConstant: 40),
      iconView.bottomAnchor.constraint(lessThanOrEqualTo: adView.bottomAnchor, constant: -12),

      headline.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
      headline.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
      headline.trailingAnchor.constraint(equalTo: cta.leadingAnchor, constant: -8),

      cta.centerYAnchor.constraint(equalTo: iconView.centerYAnchor),
      cta.trailingAnchor.constraint(equalTo: adView.trailingAnchor, constant: -12),
      cta.heightAnchor.constraint(greaterThanOrEqualToConstant: 32),
    ])

    adView.nativeAd = nativeAd
    return adView
  }
}
