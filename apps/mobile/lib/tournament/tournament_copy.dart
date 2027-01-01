import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/tournament/personal_records_repository.dart';

enum BadgeProvenanceLabel {
  f2bPublication,
  serverAward,
  localGuest,
  unavailable,
}

/// English and Turkish copy for the tournament UAT.
///
/// Material's built-in delegate in this app is English-only, so tournament
/// strings follow [TournamentLocale] rather than replacing that delegate.
final class TournamentLocale extends InheritedWidget {
  const TournamentLocale({
    super.key,
    required this.locale,
    required super.child,
  });

  final Locale locale;

  static Locale of(BuildContext context) {
    final inherited = context
        .dependOnInheritedWidgetOfExactType<TournamentLocale>();
    return inherited?.locale ?? const Locale('en');
  }

  @override
  bool updateShouldNotify(TournamentLocale oldWidget) =>
      oldWidget.locale != locale;
}

final class TournamentCopy {
  const TournamentCopy(this.locale);

  final Locale locale;

  bool get isTurkish => locale.languageCode == 'tr';

  String pick(String english, String turkish) => isTurkish ? turkish : english;

  static TournamentCopy of(BuildContext context) {
    return TournamentCopy(TournamentLocale.of(context));
  }

  String get appTitle => 'Puzzle Duel';
  String get tagline => pick(
    'Match shapes. Clear lines.',
    'Şekilleri eşleştir. Satırları temizle.',
  );
  String get dailyChallenge => pick('Daily challenge', 'Günlük mücadele');
  String get weeklyTournament => pick('Weekly tournament', 'Haftalık turnuva');
  String get sixGames => pick('Six games', 'Altı oyun');
  String get playToday => pick('Start tournament', 'Turnuvaya başla');
  String get startChallenge => pick('Start challenge', 'Mücadeleye başla');
  String get continueTournament =>
      pick('Continue tournament', 'Turnuvaya devam et');
  String get resume => pick('Resume tournament', 'Turnuvaya devam et');
  String get notAvailableYet => pick('Not available yet', 'Henüz açılmadı');
  String get playDayLabel => pick('Play', 'Oyna');
  String get completedDayLabel => pick('Completed', 'Tamamlandı');
  String get readyHeadline =>
      pick('Today’s tournament is open', 'Bugünün turnuvası açık');
  String get guestTournamentHeadline =>
      pick('Join tournament', 'Turnuvaya katıl');
  String get guestTournamentBody => pick(
    'Sign in with Apple or Google to enter the tournament.',
    'Turnuvaya katılmak için Apple veya Google hesabınla oturum aç.',
  );
  String get guestWeekInvite => pick(
    'Sign in to join the tournament and save your progress.',
    'Turnuvaya katılmak ve ilerlemeni kaydetmek için oturum açabilirsin.',
  );
  String get progressHeadline =>
      pick('Tournament in progress', 'Turnuva sürüyor');
  String get completedHeadline =>
      pick("Today's tournament completed", 'Bugünün turnuvası tamamlandı');
  String get pastChallengeHeadline =>
      pick('Past challenge selected', 'Geçmiş mücadele seçildi');
  String get latePlayExplanation => pick(
    'Points earned from this challenge count toward your weekly ranking.',
    'Bu mücadeleden kazandığın puanlar haftalık sıralamana eklenir.',
  );
  String weeklyProgressLabel(int completed, int total) => pick(
    'Weekly progress · $completed/$total completed',
    'Haftalık ilerleme · $completed/$total tamamlandı',
  );
  String playablePastChallenges(int count) {
    if (count <= 0) return '';
    if (count == 1) {
      return pick(
        '1 past challenge is playable.',
        '1 geçmiş mücadele oynanabilir.',
      );
    }
    return pick(
      '$count past challenges are playable.',
      '$count geçmiş mücadele oynanabilir.',
    );
  }

  String get weekClosed => pick('This week is closed', 'Bu hafta kapandı');
  String get weeklyRankings => pick('Weekly rankings', 'Haftalık sıralama');
  String get practiceLevels =>
      pick('Easy · Medium · Hard', 'Kolay · Orta · Zor');

  String get yourRank => pick('YOUR RANK', 'SENİN SIRAN');
  String get rankCaption => pick('Verified rank', 'Doğrulanmış sıra');
  String get settingsTitle => pick('Settings', 'Ayarlar');
  String get profile => pick('Profile', 'Profil');
  String get editProfile => pick('Edit', 'Düzenle');
  String get publicProfile => pick('Player', 'Oyuncu');
  String get previewProfile => pick('Preview', 'Önizle');
  String get previewProfileTitle => pick('Preview', 'Önizleme');
  String get publicPreviewExplanation => pick(
    'This is how other eligible signed-in players see your saved profile.',
    'Giriş yapmış ve erişim izni olan diğer oyuncular profilini böyle görüyor.',
  );
  String get visibilityLimitedNotice => pick(
    'Other players currently see a system nickname and no showcase. Your nickname and showcase above stay private until you turn visibility on.',
    'Diğer oyuncular şu an sistem takma adını ve boş vitrini görüyor. Yukarıdaki takma adın ve vitrinin, görünürlüğü açana kadar sana özel kalır.',
  );
  String get visibilitySettingsAction =>
      pick('Visibility settings', 'Görünürlük ayarları');
  String get previewShowcaseHidden => pick(
    'Your showcase is hidden from other players until visibility is on. This is not an empty showcase.',
    'Vitrinin, görünürlük açılana kadar diğer oyunculardan gizli. Bu boş bir vitrin değildir.',
  );
  String get previewVisibilityLimited => pick(
    'Other players see a system nickname until you turn visibility on.',
    'Görünürlüğü açana kadar diğer oyuncular sistem takma adını görür.',
  );
  String get profileShowcaseTitle => pick('Badge showcase', 'Rozet vitrini');
  String get profilePracticeBadge => pick('Practice', 'Pratik');
  String get profileActivityBadge => pick('Activity', 'Etkinlik');
  String get saveProfile => pick('Save', 'Kaydet');
  String get cancelProfile => pick('Cancel', 'Vazgeç');
  String get nicknameLabel => pick('Nickname', 'Takma ad');
  String get providerPhotoLabel => pick('Profile photo', 'Profil fotoğrafı');
  String get providerPhotoReadOnlyHint => pick(
    'Shown from your Google account when available. Sign in with Apple does not provide a photo.',
    'Varsa Google hesabındaki fotoğraf gösterilir. Apple ile giriş fotoğraf sağlamaz.',
  );
  String get showcaseLabel => pick('Showcase', 'Vitrin');
  String get showcaseHint => pick(
    'Choose up to three earned badges. Prestige stays current.',
    'En fazla üç kazanılmış rozet seç. Prestij güncel kalır.',
  );
  String get emptyShowcase =>
      pick('No badges in the showcase yet.', 'Vitrinde henüz rozet yok.');
  String get verifiedRecords =>
      pick('Verified tournament bests', 'Doğrulanmış turnuva rekorları');
  String get noVerifiedRecord =>
      pick('No verified record yet.', 'Henüz doğrulanmış rekor yok.');
  String get practiceBadgeNote => pick(
    'Practice badge. Not a verified tournament result.',
    'Pratik rozeti. Doğrulanmış turnuva sonucu değildir.',
  );
  String get activityBadgeNote => pick(
    'Activity badge. Not a verified tournament result.',
    'Etkinlik rozeti. Doğrulanmış turnuva sonucu değildir.',
  );
  String get visibilityTerms => pick(
    'My nickname, Google profile photo (if available) and showcase are visible to signed-in players. I can revoke this by clearing visibility consent.',
    'Takma adım, Google profil fotoğrafım (varsa) ve vitrinim giriş yapmış oyunculara görünür. Görünürlük onayını kaldırarak bunu geri alabilirim.',
  );
  String get termsNotApproved => pick(
    'Visibility terms are not approved yet.',
    'Görünürlük koşulları henüz onaylanmadı.',
  );
  String get profileSyncFailed => pick(
    'Profile sync failed. Pull to refresh and try again.',
    'Profil eşitlemesi başarısız oldu. Yenileyip tekrar dene.',
  );
  String get profileRetry => pick('Try again', 'Yeniden dene');
  String get profileStale => pick(
    'Couldn\'t refresh. Showing the last loaded profile for this account.',
    'Yenilenemedi. Bu hesap için son yüklenen profil gösteriliyor.',
  );
  String get publicProfileEmpty =>
      pick('No public nickname yet.', 'Henüz herkese açık takma ad yok.');
  String get reportPlayer => pick('Report', 'Bildir');
  String get blockPlayer => pick('Block', 'Engelle');
  String get unblockPlayer => pick('Unblock', 'Engeli kaldır');
  String get reportSent => pick('Report sent.', 'Bildirim iletildi.');
  String get profileSaved => pick('Profile saved.', 'Profil kaydedildi.');
  String get guestPublicDenied => pick(
    'Public profiles are available on a verified account.',
    'Herkese açık profiller doğrulanmış hesapta açılır.',
  );
  String get profileUnavailable =>
      pick('This profile is not available.', 'Bu profil kullanılamıyor.');
  String nicknameError(String? code) => switch (code) {
    'NICKNAME_TAKEN' => pick(
      'That nickname is taken.',
      'Bu takma ad kullanılıyor.',
    ),
    'NICKNAME_RESERVED' => pick(
      'That nickname is reserved.',
      'Bu takma ad ayrılmış.',
    ),
    'NICKNAME_COOLDOWN' => pick(
      'You can change this nickname again in 7 days.',
      'Bu takma adı 7 gün sonra yeniden değiştirebilirsin.',
    ),
    'NICKNAME_INVALID' => pick(
      'Use 3–20 letters or numbers.',
      '3–20 harf veya rakam kullan.',
    ),
    'TERMS_REQUIRED' => pick(
      'Accept visibility before saving.',
      'Kaydetmeden önce görünürlüğü kabul et.',
    ),
    'REVISION_CONFLICT' => pick(
      'This profile changed. Refresh and try again.',
      'Profil değişti. Yenile ve yeniden dene.',
    ),
    'SHOWCASE_INVALID' => pick(
      'Choose only earned badges.',
      'Yalnızca kazanılmış rozetleri seç.',
    ),
    _ => pick('Could not save the profile.', 'Profil kaydedilemedi.'),
  };
  String get profileLater => pick(
    'Player profile arrives in a later update.',
    'Oyuncu profili sonraki güncellemede gelecek.',
  );
  String get playerFallback => pick('Player', 'Oyuncu');
  String get personalRecordsTitle =>
      pick('Personal records', 'Kişisel rekorlar');

  /// Guest / logged-out profile — Practice-only list (no All/Tournament segments).
  String get practiceRecordsTitle =>
      pick('Practice records', 'Pratik rekorları');
  String get personalRecordsSegmentAll => pick('All', 'Tümü');
  String get personalRecordsSegmentPractice => pick('Practice', 'Pratik');
  String get personalRecordsSegmentTournament => pick('Tournament', 'Turnuva');
  String get personalRecordsBlurb => pick(
    'Best scores on this device and your verified account. Tournament rows come from official results.',
    'Bu cihaz ve doğrulanmış hesabındaki en iyi skorlar. Turnuva satırları resmi sonuçlardandır.',
  );
  String get practiceRecordsBlurb => pick(
    'Your best scores from completed practice games on this device.',
    'Bu cihazda tamamladığın pratik oyunlarındaki en iyi skorlar.',
  );
  String get personalRecordsSourcePractice => pick('Practice', 'Pratik');
  String get personalRecordsSourceTournament => pick('Tournament', 'Turnuva');
  String personalRecordsSyncStatus(PersonalRecordsSyncStatus status) =>
      switch (status) {
        PersonalRecordsSyncStatus.idle => '',
        PersonalRecordsSyncStatus.syncing => pick(
          'Syncing records…',
          'Rekorlar eşitleniyor…',
        ),
        PersonalRecordsSyncStatus.pendingUpload => pick(
          'Upload pending when online.',
          'Çevrimiçi olunca yükleme bekliyor.',
        ),
        PersonalRecordsSyncStatus.upToDate => pick(
          'Records up to date.',
          'Rekorlar güncel.',
        ),
        PersonalRecordsSyncStatus.offline => pick(
          'Offline. Showing local records.',
          'Çevrimdışı. Yerel rekorlar gösteriliyor.',
        ),
        PersonalRecordsSyncStatus.unauthorized => pick(
          'Sign in to sync personal records.',
          'Kişisel rekorları eşitlemek için oturum aç.',
        ),
        PersonalRecordsSyncStatus.serverError => pick(
          'Could not refresh records.',
          'Rekorlar yenilenemedi.',
        ),
      };
  String get noPersonalBest => pick('No record yet.', 'Henüz rekorun yok.');
  String get personalRecordsLoading =>
      pick('Loading records…', 'Rekorlar yükleniyor…');
  String get unverifiedLocal => pick('Local only', 'Yalnızca yerel');
  String get badgeCollectionTitle =>
      pick('Badge collection', 'Rozet koleksiyonu');
  String get badgeCollectionBlurb => pick(
    'Achievements evolve with prestige frames. Some require a verified account.',
    'Başarılar prestij çerçeveleriyle gelişir. Bazıları doğrulanmış hesap ister.',
  );
  String get badgeLoading => pick('Loading badges…', 'Rozetler yükleniyor…');
  String get badgeEmpty => pick(
    'No badges earned yet. Complete practice or tournament games to start evolving.',
    'Henüz rozet yok. Gelişmeye başlamak için pratik veya turnuva oyunu tamamla.',
  );
  String get badgeOffline => pick(
    'Offline. Practice records stay available; badges update when you reconnect.',
    'Çevrimdışı. Pratik kayıtların duruyor; rozetler bağlantı gelince güncellenir.',
  );
  String get badgeStale => pick(
    'Showing last known badges. Reconnect to refresh.',
    'Son bilinen rozetler gösteriliyor. Güncellemek için yeniden bağlanın.',
  );
  String get badgeAuthRequired => pick(
    'Sign in again to load verified badges.',
    'Doğrulanmış rozetler için yeniden oturum aç.',
  );
  String get badgeServerError =>
      pick('Badges could not be loaded.', 'Rozetler yüklenemedi.');
  String get badgeLocked => pick('Locked', 'Kilitli');
  String get onTimeBadgeDescription => pick(
    'Awarded when the daily tournament claim starts inside the UTC day window.',
    'Günlük turnuva kaydı UTC gün penceresinde başladığında verilir.',
  );
  String get onTimeBadgeRule => pick(
    'Server-authoritative. Device clock and practice scores never grant this badge.',
    'Sunucu otoritesindedir. Cihaz saati ve pratik skorları bu rozeti vermez.',
  );
  String get loyaltyBadgeName => pick('Loyal Player', 'Sadakat');
  String get loyaltyBadgeDescription => pick(
    'One award for each UTC day with at least one completed Practice or Tournament game.',
    'En az bir tamamlanmış Pratik veya Turnuva oyunu olan her UTC günü için bir ödül.',
  );
  String get loyaltyBadgeUnlock => pick(
    'Complete a Practice or Tournament game on a UTC day.',
    'Bir UTC gününde Pratik veya Turnuva oyunu tamamla.',
  );
  String get practiceMasterBadgeName =>
      pick('Practice Master', 'Pratik Ustası');
  String get practiceMasterBadgeDescription => pick(
    'One award for every 10 distinct completed Practice games.',
    'Her 10 ayrı tamamlanmış Pratik oyunu için bir ödül.',
  );
  String get practiceMasterBadgeUnlock =>
      pick('Complete 10 Practice games.', '10 Pratik oyunu tamamla.');
  String get tournamentGuruBadgeName =>
      pick('Tournament Guru', 'Turnuva Gurusu');
  String get tournamentGuruBadgeDescription => pick(
    'Complete every required official challenge of an eligible tournament week.',
    'Uygun bir turnuva haftasının tüm zorunlu resmi mücadelelerini tamamla.',
  );
  String get tournamentGuruBadgeUnlock => pick(
    'Verified account required. Finish a full tournament week.',
    'Doğrulanmış hesap gerekir. Tam bir turnuva haftasını bitir.',
  );
  String get championBadgeName => pick('Champion', 'Şampiyon');
  String get championBadgeDescription => pick(
    'Finish first in your weekly league group after official finalization.',
    'Resmi sonuçlandıktan sonra haftalık lig grubunda birinci ol.',
  );
  String get championBadgeUnlock => pick(
    'Finish first in a finalized weekly league group. A verified account is required.',
    'Kesinleşmiş haftalık lig grubunda birinci ol. Doğrulanmış hesap gerekir.',
  );
  String get risingStarBadgeName => pick('Rising Star', 'Yükselen Yıldız');
  String get risingStarBadgeDescription => pick(
    'Awarded for each finalized promotion to a higher league.',
    'Daha yüksek lige her resmi terfi için verilir.',
  );
  String get risingStarBadgeUnlock => pick(
    'Earn a finalized promotion to a higher league. The first league assignment is not a promotion. A verified account is required.',
    'Daha yüksek lige kesinleşmiş bir terfi kazan. İlk lig ataması terfi sayılmaz. Doğrulanmış hesap gerekir.',
  );
  String get unstoppableBadgeName => pick('Unstoppable', 'Durdurulamaz');
  String get unstoppableBadgeDescription => pick(
    'One award for every seven consecutive UTC days with a completed game.',
    'Tamamlanmış oyun içeren her yedi ardışık UTC günü için bir ödül.',
  );
  String get unstoppableBadgeUnlock => pick(
    'Complete a game on seven consecutive UTC days.',
    'Yedi ardışık UTC gününde oyun tamamla.',
  );
  String get badgeNextPrestige => pick('Next prestige', 'Sonraki prestij');
  String get badgeMaxPrestige => pick('Maximum prestige', 'Azami prestij');
  String badgeRemainingToNext(int remaining) => pick(
    '$remaining more to next prestige',
    'Sonraki prestije $remaining kaldı',
  );
  String get badgeEvolutionStudioTitle =>
      pick('Badge Evolution Studio', 'Rozet Evrim Stüdyosu');
  String get badgeEvolutionStudioBlurb => pick(
    'Staging preview only. Does not change real achievements.',
    'Yalnızca staging önizlemesi. Gerçek başarıları değiştirmez.',
  );
  String badgePrestigeName(BadgePrestige prestige) => switch (prestige) {
    BadgePrestige.bronze => pick('Bronze', 'Bronz'),
    BadgePrestige.silver => pick('Silver', 'Gümüş'),
    BadgePrestige.gold => pick('Gold', 'Altın'),
    BadgePrestige.platinum => pick('Platinum', 'Platin'),
    BadgePrestige.diamond => pick('Diamond', 'Elmas'),
    BadgePrestige.mythic => pick('Mythic', 'Efsanevi'),
  };
  String profileFramePrestigeName(ProfileFrameTier tier) => switch (tier) {
    ProfileFrameTier.neutral => pick('Neutral', 'Nötr'),
    ProfileFrameTier.bronze => pick('Bronze', 'Bronz'),
    ProfileFrameTier.silver => pick('Silver', 'Gümüş'),
    ProfileFrameTier.gold => pick('Gold', 'Altın'),
    ProfileFrameTier.platinum => pick('Platinum', 'Platin'),
    ProfileFrameTier.diamond => pick('Diamond', 'Elmas'),
    ProfileFrameTier.legendary => pick('Legendary', 'Efsanevi'),
    ProfileFrameTier.mythic => pick('Mythic', 'Mistik'),
    ProfileFrameTier.immortal => pick('Immortal', 'Ölümsüz'),
    ProfileFrameTier.infinity => pick('Infinity', 'Sonsuzluk'),
  };
  String profileXpRemaining(int xp) =>
      pick('$xp XP to next level', 'Sonraki seviyeye $xp XP');
  String profileLevelChipLabel(String levelLabel) =>
      pick('Lv $levelLabel', 'Sv $levelLabel');
  String get gameplay2StudioTitle =>
      pick('Gameplay 2.0 Studio (STAGING)', 'Gameplay 2.0 Stüdyosu (STAGING)');
  String get gameplay2StudioSubtitle => pick(
    'PZD-64 core-001.v4 / gen-001.v2 UAT: COE generation at 16/15/18 occupancy, deterministic scenarios, no records or XP mutation.',
    'PZD-64 core-001.v4 / gen-001.v2 UAT: COE üretim 16/15/18 doluluk, deterministik senaryolar; rekor veya XP yazılmaz.',
  );
  String get gameplay2StudioDifficulty => pick('Difficulty', 'Zorluk');
  String get gameplay2StudioScenario => pick('Scenario', 'Senaryo');
  String get gameplay2StudioSeed => pick('Seed', 'Tohum');
  String get gameplay2StudioApplySeed => pick('Apply seed', 'Tohumu uygula');
  String get gameplay2StudioRegenerate => pick('Regenerate', 'Yeniden üret');
  String get gameplay2StudioSuggestedTap => pick('Demo tap', 'Demo hamle');
  String get gameplay2StudioRestartDemo =>
      pick('Restart + Demo', 'Yeniden başlat + Demo');
  String get gameplay2StudioAudioTitle =>
      pick('Audio comparison (Studio)', 'Ses karşılaştırması (Stüdyo)');
  String get gameplay2StudioAudioModeCombined =>
      pick('Celestial + Dark Titan', 'Celestial + Dark Titan');
  String get gameplay2StudioAudioModeCelestial =>
      pick('Celestial only', 'Yalnız Celestial');
  String get gameplay2StudioAudioExplosion =>
      pick('Explosion volume', 'Patlama sesi');
  String get gameplay2StudioAudioVoice => pick('Voice volume', 'Seslendirme');
  String get gameplay2StudioAudioOnset => pick('Voice onset', 'Ses gecikmesi');
  String get gameplay2StudioAudioVoiceEnabled =>
      pick('Voice announcements', 'Sesli anons');
  String get gameplay2StudioAudioDucking =>
      pick('Duck SFX under voice', 'Ses varken SFX kıs');
  String get gameplay2StudioAudioHint => pick(
    'Staging only. Spoken combo lines are off until a later UAT. Not in production Settings.',
    'Yalnızca staging. Konuşulan kombo anonsları bu UAT için kapalı. Production Ayarlarda yok.',
  );
  String get gameplay2StudioHapticTitle => pick('Haptics', 'Titreşim');
  String get gameplay2StudioHapticLegacy => pick('Legacy', 'Eski');
  String get gameplay2StudioHapticProgressive =>
      pick('Progressive Celestial', 'Kademeli Celestial');
  String get gameplay2StudioHapticOff => pick('Haptics off', 'Titreşim kapalı');
  String get gameplay2StudioHapticIntensity => pick('Intensity', 'Yoğunluk');
  String gameplay2StudioHapticPreview(String wave) =>
      pick('Preview $wave', 'Önizle $wave');
  String get gameplay2StudioHapticHint => pick(
    'Staging only. Initial tuning, not a frozen mix. Device Settings override this.',
    'Yalnızca staging. İlk ayar, kalıcı karışım değil. Cihaz ayarı bunu ezer.',
  );
  String get gameplay2StudioHapticPreferenceOff => pick(
    'Device haptics are off. Studio cannot turn them on.',
    'Cihaz titreşimi kapalı. Studio bunu açamaz.',
  );
  String get gameplay2StudioImpactTitle =>
      pick('Combo Escalation Studio', 'Kombo Yükselme Stüdyosu');
  String get gameplay2StudioImpactLegacy => pick('Legacy', 'Eski');
  String get gameplay2StudioImpactCelestial =>
      pick('Celestial Impact V2', 'Celestial Impact V2');
  String get gameplay2StudioImpactHint => pick(
    'Staging only. Previews use the gameplay presentation and do not write a record.',
    'Yalnızca staging. Önizleme oyun sunumunu kullanır ve kayıt yazmaz.',
  );
  String get gameplay2StudioImpactReduced =>
      pick('Preview reduced motion', 'Azaltılmış hareket önizlemesi');
  String get gameplay2StudioImpactReducedHint => pick(
    'Comparison only. The system accessibility setting stays in control.',
    'Yalnızca karşılaştırma. Sistem erişilebilirlik ayarı geçerliliğini korur.',
  );
  String get gameplay2StudioImpactReducedOs => pick(
    'Reduced motion is on in system settings.',
    'Azaltılmış hareket sistem ayarlarında açık.',
  );
  String gameplay2StudioImpactPreview(int wave) =>
      pick('W$wave preview', 'W$wave önizleme');
  String get gameplay2StudioImpactSequence => pick('W1 to W6', 'W1 → W6');
  String get gameplay2StudioAtmosphereTitle =>
      pick('Celestial Combo Atmosphere', 'Göksel Kombo Atmosferi');
  String get gameplay2StudioAtmosphereHint => pick(
    'Staging only. Visual preview. It does not write a score, XP, or record.',
    'Yalnızca staging. Görsel önizleme. Skor, XP veya rekor yazmaz.',
  );
  String get gameplay2StudioAtmospherePulse => pick('4× EFSANE', '4× EFSANE');
  String get gameplay2StudioAtmosphereLightning =>
      pick('5× İNANILMAZ', '5× İNANILMAZ');
  String get gameplay2StudioAtmosphereSiren =>
      pick('6× DURDURULAMAZ', '6× DURDURULAMAZ');
  String get gameplay2StudioAtmosphereSequence =>
      pick('4× → 5× → 6×', '4× → 5× → 6×');
  String get gameplay2StudioAtmosphereSirenChain =>
      pick('6× → 7× → 8×', '6× → 7× → 8×');
  String get gameplay2StudioAtmosphereDuration => pick('Duration', 'Süre');
  String get gameplay2StudioAtmosphereGlow => pick('Glow', 'Işıma');
  String get gameplay2StudioAtmosphereParticles =>
      pick('Particles', 'Parçacık');
  String get gameplay2StudioFinaleGapQuiet =>
      pick('Finale gap, no cascade', 'Final boşluğu, kaskadsız');
  String get gameplay2StudioFinaleGapCascade =>
      pick('Finale gap, with cascade', 'Final boşluğu, kaskadlı');
  String get gameplay2StudioAudioMute =>
      pick('Mute gameplay audio', 'Oyun sesini kapat');
  String get gameplay2StudioPreviewPlace => pick(
    'Preview placement (not engine verification)',
    'Yerleştirme önizlemesi (motor doğrulaması değil)',
  );
  String get gameplay2StudioPreviewReject => pick(
    'Preview reject (not engine verification)',
    'Red önizlemesi (motor doğrulaması değil)',
  );
  String get gameplay2StudioPreviewFinale => pick(
    'Preview finale (not engine verification)',
    'Final önizlemesi (motor doğrulaması değil)',
  );
  String get gameplay2StudioQuietTerminal =>
      pick('Game end, no cascade', 'Oyun sonu, kaskadsız');
  String get gameplay2StudioCascadeTerminal =>
      pick('Game end, this cascade', 'Oyun sonu, bu kaskad');
  String get gameplay2StudioRapidReject =>
      pick('Rapid rejected taps', 'Hızlı reddedilen hamle');
  String get gameplay2StudioTerminalBanner => pick(
    'Game complete. Finale continues with this result.',
    'Oyun bitti. Final sesi bu sonuçla sürer.',
  );
  String gameplay2StudioAudioVoiceState(bool allowed) => pick(
    allowed ? 'Final-tier voice on' : 'Final-tier voice off',
    allowed ? 'Son kademe sesi açık' : 'Son kademe sesi kapalı',
  );
  String get gameplay2StudioLoadError => pick('Load error', 'Yükleme hatası');
  String get gameplay2StudioMetricsTitle =>
      pick('Engine metrics', 'Motor metrikleri');
  String get gameplay2StudioMetricOccupied =>
      pick('Occupied cells', 'Dolu hücreler');
  String get gameplay2StudioMetricSpecials =>
      pick('Special stones', 'Özel taşlar');
  String get gameplay2StudioMetricBonus =>
      pick('Bonus moves granted', 'Verilen ek hamle');
  String get gameplay2StudioMetricLastWaves =>
      pick('Last move waves', 'Son hamle dalgaları');
  String get gameplay2StudioMetricGenLatency =>
      pick('Generation latency', 'Üretim süresi');
  String get gameplay2StudioMetricStateHash =>
      pick('stateHashV4', 'stateHashV4');
  String get gameplay2StudioSpecialPreviews =>
      pick('Special stone marks (overlay)', 'Özel taş işaretleri (üst katman)');
  String gameplay2StudioScoreLine(int score, int turns) => pick(
    'Score $score · turns used $turns',
    'Skor $score · kullanılan hamle $turns',
  );

  String get levelFrameStudioTitle =>
      pick('Level Frame Studio (STAGING)', 'Seviye Çerçeve Stüdyosu (STAGING)');
  String get levelFrameStudioSubtitle => pick(
    'PZD-65 final PNG artwork vs legacy thin rings. Production Profile Option C: 253/104; Compact stays 36. Badge centers unchanged. No live XP mutation.',
    'PZD-65 nihai PNG artwork ile eski ince halkalar. Production Profile Option C: 253/104; Compact 36. Rozet merkezleri aynı. Canlı XP değişmez.',
  );
  String get levelFrameStudioFootprintLine => pick(
    'Production ProfileFrame: outer 253 / photo 104 (Option C). Compact/leaderboard: outer 36 unchanged. Studio left column = legacy rings only.',
    'Production ProfileFrame: dış 253 / foto 104 (Option C). Compact/leaderboard: dış 36 sabit. Stüdyo sol sütun yalnızca eski halkalar.',
  );
  String get levelFrameStudioAppearanceSection =>
      pick('Studio appearance', 'Stüdyo görünümü');
  String get levelFrameStudioBrightnessSystem => pick('System', 'Sistem');
  String get levelFrameStudioBrightnessLight => pick('Light', 'Aydınlık');
  String get levelFrameStudioBrightnessDark => pick('Dark', 'Karanlık');
  String get levelFrameStudioReduceMotion => pick(
    'Reduced motion (Studio override)',
    'Azaltılmış hareket (Stüdyo geçersiz kılma)',
  );
  String get levelFrameStudioFocusCompareSection => pick(
    'Focus compare (legacy rings | final PNG artwork)',
    'Odak karşılaştırma (eski halkalar | nihai PNG artwork)',
  );
  String get levelFrameStudioAllTiersSection => pick(
    'All tiers — legacy profile/compact · final PNG profile/compact',
    'Tüm katmanlar — eski profil/kompakt · nihai PNG profil/kompakt',
  );
  String get levelFrameStudioProductionLabel =>
      pick('Legacy rings', 'Eski halkalar');
  String get levelFrameStudioPremiumCandidateLabel =>
      pick('Artwork V2 (production)', 'Artwork V2 (production)');

  String get levelFrameStudioCelestialQaSection => pick(
    'Artwork V2 on celestial / navy / black / light',
    'Artwork V2 — göksel / lacivert / siyah / açık',
  );
  String get levelFrameStudioBadgeSection => pick(
    'Badge Evolution — same frame family + existing centers',
    'Rozet Evrimi — aynı çerçeve ailesi + mevcut merkezler',
  );
  String get levelFrameStudioRealSizeSection => pick(
    'Real-size profile preview (aperture-matched PNG)',
    'Gerçek boyutlu profil önizleme (açıklığa uyan PNG)',
  );
  String get levelFrameStudioPrototypeSection => pick('Prototype', 'Prototip');
  String get levelFrameStudioTierSection =>
      pick('Tier palette', 'Katman paleti');
  String get levelFrameStudioLevelSamples =>
      pick('Large level layout samples', 'Büyük seviye etiket örnekleri');
  String get levelFrameStudioCompactHint => pick(
    'Leaderboard compact size (production 28 px photo / 36 outer)',
    'Liderlik kompakt boyutu (production 28 px foto / 36 dış)',
  );
  String levelFrameStudioPaletteLine({
    required String tierWire,
    required int level,
  }) => pick(
    '$tierWire palette · preview L$level',
    '$tierWire paleti · önizleme S$level',
  );
  String progressionSeriesXpAwardBanner({
    required int xpGranted,
    int? newLevel,
    int levelsGained = 0,
  }) {
    if (levelsGained > 0 && newLevel != null) {
      return pick(
        '+$xpGranted XP · Level up! You reached level $newLevel.',
        '+$xpGranted XP · Seviye atladın! Seviye $newLevel oldun.',
      );
    }
    return pick(
      '+$xpGranted XP toward your next level.',
      'Sonraki seviyene +$xpGranted XP.',
    );
  }

  String get profileNoActivity => pick(
    'No completed practice games on this device yet.',
    'Bu cihazda henüz tamamlanmış pratik oyunu yok.',
  );
  String profileActivitySummary(int completed) => pick(
    '$completed completed practice game${completed == 1 ? '' : 's'} on this device.',
    'Bu cihazda $completed tamamlanmış pratik oyunu.',
  );

  /// Device-local practice completion count. Showcase earned counts are
  /// account achievements and must not be described as this history.
  String profileLocalPracticeLine(int localCompletedCount) =>
      localCompletedCount == 0
      ? pick(
          'No completed practice games are stored on this device. Showcase counts are account achievements, not this device\'s history.',
          'Bu cihazda kayıtlı tamamlanmış pratik oyunu yok. Vitrindeki sayılar hesap başarısıdır; bu cihazın geçmişi değildir.',
        )
      : pick(
          '$localCompletedCount completed practice game${localCompletedCount == 1 ? '' : 's'} are stored on this device. Showcase counts are account achievements.',
          'Bu cihazda $localCompletedCount tamamlanmış pratik oyunu kayıtlı. Vitrindeki sayılar hesap başarısıdır.',
        );
  String badgeEarnedCount(int count) => pick(
    count == 1 ? 'Earned once' : 'Earned $count times',
    count == 1 ? '1 kez kazanıldı' : '$count kez kazanıldı',
  );
  String badgeLastEarned(String day) =>
      pick('Last earned $day', 'Son kazanım $day');
  String badgeProvenanceLabel(BadgeProvenanceLabel provenance) =>
      switch (provenance) {
        BadgeProvenanceLabel.f2bPublication => pick(
          'Source: verified tournament publication',
          'Kaynak: doğrulanmış turnuva yayını',
        ),
        BadgeProvenanceLabel.serverAward => pick(
          'Source: server-verified award',
          'Kaynak: sunucu doğrulamalı ödül',
        ),
        BadgeProvenanceLabel.localGuest => pick(
          'Source: local guest progress',
          'Kaynak: yerel misafir ilerlemesi',
        ),
        BadgeProvenanceLabel.unavailable => pick(
          'Source: not verified on this device',
          'Kaynak: bu cihazda doğrulanmadı',
        ),
      };
  String recordMeta({
    required String completedAt,
    required String rulesVersion,
    int? moveCount,
  }) {
    final date = completedAt.length >= 10
        ? completedAt.substring(0, 10)
        : completedAt;
    final moves = moveCount == null
        ? ''
        : pick(' · $moveCount moves', ' · $moveCount hamle');
    return pick('$date · $rulesVersion$moves', '$date · $rulesVersion$moves');
  }

  String get soundBody => pick(
    'Sounds for placements, clears, and results.',
    'Yerleştirme, temizleme ve sonuç sesleri.',
  );
  String get hapticsBody => pick(
    'Vibration for selections and results.',
    'Seçim ve sonuç titreşimi.',
  );
  String get showMore =>
      pick('Show more verified scores', 'Daha fazla doğrulanmış puan');
  String get serverRanks => pick(
    'Ranks and scores come from the server.',
    'Sıra ve puan sunucudan gelir.',
  );
  String get oneVerified => pick(
    'One verified score on this board.',
    'Bu tabloda bir doğrulanmış puan var.',
  );
  String get personalBest =>
      pick('Personal best on this device', 'Bu cihazdaki en iyi sonuç');
  String get bestOnDevice => pick('Best on this device', 'Bu cihazdaki en iyi');
  String get stageComplete => pick('Stage complete', 'Aşama tamam');
  String get previousWeek => pick('Previous week', 'Önceki hafta');
  String get newerWeek => pick('Later week', 'Sonraki hafta');
  String get continueNext => pick('Continue', 'Devam');
  String get viewResults => pick('View results', 'Sonuçları gör');
  String get returnHome => pick('Return Home', 'Ana sayfaya dön');
  String get homeAction => pick('Home', 'Ana sayfa');
  String get viewLeaderboard => pick('View Leaderboard', 'Sıralamayı gör');
  String get seeGames => pick("Today's games", 'Bugünün oyunları');
  String get dailyBoard => pick('Daily leaderboard', 'Günlük sıralama');
  String get weeklyBoard => pick('Weekly leaderboard', 'Haftalık sıralama');
  String get readyBody => pick(
    'One daily entry. Six games. The server scores every move.',
    'Günde bir giriş. Altı oyun. Her hamleyi sunucu puanlar.',
  );
  String get alreadyClaimed => pick(
    'Today is already claimed. This is the same series.',
    'Bugün zaten alındı. Aynı seri devam ediyor.',
  );
  String get completedBody =>
      pick('Today’s tournament is complete.', 'Bugünün turnuvası tamam.');
  String get verifiedScore => pick('Verified score', 'Doğrulanmış puan');
  String get currentScore => pick('Current score', 'Güncel puan');
  String get scoreUnavailable =>
      pick('Score not published yet', 'Puan henüz yayımlanmadı');
  String get onTime => pick('On-Time', 'Zamanında');
  String get onTimeMissing =>
      pick('On-Time not awarded', 'Zamanında rozeti yok');
  String get overviewTitle => pick("Today's six games", 'Bugünün altı oyunu');
  String get overviewBody => pick(
    'E1, E2 and E3 are Easy. M1 and M2 are Medium. H1 is Hard. Each board comes from the server.',
    'E1, E2 ve E3 Kolay. M1 ve M2 Orta. H1 Zor. Her tahta sunucudan gelir.',
  );
  String get back => pick('Back', 'Geri');
  String get leaveTitle => pick('Leave this game?', 'Bu oyundan çıkılsın mı?');
  String get leaveBody => pick(
    'Today’s series stays on the server. You can resume it from Home. Leaving does not add time.',
    'Bugünün serisi sunucuda durur. Ana sayfadan devam edebilirsin. Çıkmak süre eklemez.',
  );
  String get stay => pick('Keep playing', 'Oynamaya devam');
  String get leave => pick('Go to Home', 'Ana sayfaya git');
  String get selectPiece => pick('Selected', 'Seçili');
  String get sending => pick('Sending this move…', 'Bu hamle gönderiliyor…');
  String get unknownCommand => pick(
    'The outcome is unknown. Retry only this move.',
    'Sonuç bilinmiyor. Yalnızca bu hamleyi yeniden dene.',
  );
  String get retrySame =>
      pick('Retry the same move', 'Aynı hamleyi yeniden dene');
  String get idle => pick('Time to move', 'Hamle süresi');
  String get leaderboard => pick('Leaderboard', 'Sıralama');
  String get leagueStandings => pick('League standings', 'Lig Sıralaması');
  String get leagueToday =>
      pick("Today's performances", 'Bugünün Performansları');
  String get leagueSummit => pick('Summit', 'Zirve');
  String get leagueLoadMore => pick('More', 'Daha fazla');
  String get leagueProvisional =>
      pick('Weekly ranking is provisional.', 'Haftalık sıralama geçicidir.');
  String get leagueFinal => pick('Week finalized.', 'Hafta kesinleşti.');
  String get leagueOnTime => pick('On time', 'Zamanında');
  String leagueZone(String zone) => switch (zone) {
    'promote' => pick('Promotion zone', 'Terfi bölgesi'),
    'relegate' => pick('Relegation zone', 'Düşüş bölgesi'),
    _ => pick('Safe zone', 'Ligde kalma'),
  };
  String leagueTimeLeft(String weekEndUtc) =>
      pick('Week ends $weekEndUtc UTC', 'Hafta bitişi $weekEndUtc UTC');
  String leagueFinalOutcome(String kind) => switch (kind) {
    'promote' => pick('Promoted', 'Terfi'),
    'relegate' || 'inactivity_relegate' => pick('Relegated', 'Düşüş'),
    _ => pick('Stayed in league', 'Ligde kaldı'),
  };
  String get viewPlayerProfile =>
      pick('View player profile', 'Oyuncu profilini görüntüle');
  String get currentPlayerRank => pick('Your ranking', 'Senin sıran');
  String get summitRankUnavailable =>
      pick('Not ranked on this Summit page.', 'Bu Zirve sayfasında sıran yok.');
  String get leagueRankLabel => pick('League rank', 'Lig sırası');
  String get summitRankLabel => pick('Summit rank', 'Zirve sırası');
  String get weeklyScoreLabel => pick('Weekly score', 'Haftalık skor');
  String get competitionUnavailable =>
      pick('Ranking unavailable.', 'Sıralama bilgisi yok.');
  String get closeProfilePreview => pick('Close', 'Kapat');
  String get tournamentMode => pick('Tournament', 'Turnuva');
  String get tournamentModeBlurb =>
      pick('Daily ranked series', 'Günlük sıralamalı seri');
  String get womboCombo => 'Wombo Combo';
  String get womboComboBlurb => pick('8×8 combo hunt', '8×8 combo avı');
  String get womboComboNew => pick('NEW MODE', 'YENİ MOD');
  String get womboComboIntro => pick(
    'Chain combos on an 8×8 board. Connect four or more matching shapes horizontally or vertically.',
    '8×8 tahtada combo zincirle. Aynı şekilden dört veya daha fazla taşı yatay ya da dikey bağla.',
  );
  String get womboComboStart => pick('Start Wombo Combo', 'Wombo Combo başlat');
  String get womboComboDone =>
      pick('Wombo Combo complete', 'Wombo Combo bitti');
  String get womboComboXpPending => pick(
    'XP is confirmed by the server after this session.',
    'XP bu oturumdan sonra sunucu tarafından onaylanır.',
  );
  String womboComboXpAwarded(int xp) => pick('+$xp XP', '+$xp XP');
  String womboComboExtraMoves(int moves) =>
      pick('+$moves extra moves', '+$moves ekstra hamle');
  String get leagueRanking => pick('League / Ranking', 'Lig / Sıralama');
  String get leagueRankingBlurb =>
      pick('Weekly league table', 'Haftalık lig tablosu');
  String get practice => pick('Practice', 'Pratik Yap');
  String get practiceTitle => pick('Practice', 'Pratik Yap');
  String get practiceBlurb => pick(
    'Unlimited puzzles. Not ranked and not part of today’s tournament.',
    'Sınırsız bulmaca. Sıralamaya girmez ve bugünün turnuvasına yazılmaz.',
  );
  String get authSheetTitle =>
      pick('Sign in to Puzzle Duel', 'Puzzle Duel\'e giriş yap');
  String get authSheetBody => pick(
    'Continue with Apple or Google. Your local practice progress may require confirmation before switching to an existing linked account.',
    'Apple veya Google ile devam et. Mevcut hesaba geçerken yerel pratik ilerlemen onay isteyebilir.',
  );
  String get accountSwitchTitle =>
      pick('Switch to your linked account?', 'Mevcut hesabına geçilsin mi?');
  String get accountSwitchBody => pick(
    'This Apple or Google account is already linked to another Puzzle Duel player. Your guest progress on this device will not be merged automatically.',
    'Bu Apple veya Google hesabı başka bir Puzzle Duel oyuncusuna bağlı. Bu cihazdaki misafir ilerlemen otomatik birleştirilmez.',
  );
  String get accountSwitchConfirm =>
      pick('Switch to my account', 'Mevcut hesabıma geç');
  String get accountSwitchKeepGuest =>
      pick('Stay as guest', 'Misafir olarak kal');
  String get authLinkSectionTitle =>
      pick('Link this guest account', 'Bu misafir hesabını bağla');
  String get authLoginSectionTitle =>
      pick('Sign in to an existing account', 'Mevcut hesaba giriş yap');
  String get authConflictBody => pick(
    'This Apple or Google account is already linked to another Puzzle Duel player. Your guest progress was not changed. Sign into the existing account only if you intend to switch — identities are never merged.',
    'Bu Apple veya Google hesabı başka bir Puzzle Duel oyuncusuna bağlı. Misafir ilerlemen değişmedi. Yalnızca hesap değiştirmek istiyorsan mevcut hesaba giriş yap — kimlikler asla birleştirilmez.',
  );
  String get authRecoveryBody => pick(
    'Your account may already be verified, but this device could not finish saving the session. Sign in again with the same Apple or Google account to restore progress. A new guest account will not be created.',
    'Hesabın doğrulanmış olabilir ancak oturum bu cihazda tamamlanamadı. İlerlemeyi geri yüklemek için aynı Apple veya Google hesabıyla yeniden giriş yap. Yeni misafir hesabı oluşturulmaz.',
  );
  String get continueWithApple =>
      pick('Continue with Apple', 'Apple ile devam et');
  String get continueWithGoogle =>
      pick('Continue with Google', 'Google ile devam et');
  String get signInExistingApple =>
      pick('Sign in with Apple', 'Apple ile giriş yap');
  String get signInExistingGoogle =>
      pick('Sign in with Google', 'Google ile giriş yap');
  String get keepGuestProgress =>
      pick('Keep guest progress', 'Misafir ilerlemesini koru');
  String get cancel => pick('Cancel', 'İptal');
  String get signInToPlay =>
      pick('Sign in to play tournament', 'Turnuva için oturum aç');
  String get signOutConfirmTitle => pick('Sign out?', 'Oturum kapatılsın mı?');
  String get signOutConfirmBody => pick(
    'You will return to a guest account on this device. Tournament play will require verification again. Practice stays available.',
    'Bu cihazda misafir hesaba döneceksin. Turnuva için yeniden doğrulama gerekir. Pratik açık kalır.',
  );
  String get signOutConfirmAction => pick('Sign out', 'Oturumu kapat');
  String get logoutSucceeded => pick(
    'Signed out. You are playing as a guest.',
    'Oturum kapatıldı. Misafir olarak devam ediyorsun.',
  );
  String get logoutFailed => pick(
    'Sign-out could not be completed. Try again.',
    'Oturum kapatılamadı. Yeniden dene.',
  );
  String get loginSucceeded =>
      pick('Signed in successfully.', 'Oturum açıldı.');
  String get loginFailed => pick(
    'Sign-in could not be completed. Try again.',
    'Oturum açılamadı. Yeniden dene.',
  );
  String get rankedAuthRequired => pick(
    'Sign in to enter the tournament.',
    'Turnuvaya katılmak için oturum açmalısın.',
  );
  String get sessionRecoveryRequired => pick(
    'Your session could not be restored. You can keep practicing or recover your account.',
    'Oturumunuz yeniden kurulamadı. Pratik yapmaya devam edebilir veya hesabınızı kurtarabilirsiniz.',
  );
  String get restoreSession => pick('Restore session', 'Oturumu kurtar');
  String get sessionRecoveryTitle => pick(
    'Tournament login needs attention',
    'Turnuva girişi dikkat gerektiriyor',
  );
  String get sessionRecoveryPureGuest => pick(
    'Your session could not be restored. You can keep practicing or recover your account.',
    'Oturumunuz yeniden kurulamadı. Pratik yapmaya devam edebilir veya hesabınızı kurtarabilirsiniz.',
  );
  String get sessionRecoveryTransient => pick(
    'Tournament connection is temporarily unavailable. Practice stays open. Retry when the network returns — a new guest account will not be created.',
    'Turnuva bağlantısı geçici olarak yok. Pratik açık kalır. Ağ gelince yeniden dene — yeni misafir hesap oluşturulmaz.',
  );
  String get retryConnection =>
      pick('Retry connection', 'Bağlantıyı yeniden dene');
  String get recoverMyAccount => pick('Recover my account', 'Hesabımı kurtar');
  String get startAsNewGuest =>
      pick('Start as a new guest', 'Yeni misafir olarak başla');
  String get startAsNewGuestConfirmTitle =>
      pick('Start as a new guest?', 'Yeni misafir olarak başlansın mı?');
  String get startAsNewGuestConfirmBody => pick(
    'If you start with a new guest account, you may lose access to your previous account and progress. Do you want to continue?',
    'Yeni bir misafir hesabıyla başlarsanız önceki hesabınıza ve ilerlemenize erişiminizi kaybedebilirsiniz. Devam etmek istiyor musunuz?',
  );
  String get sendDiagnosticsRecovery => pick('Send diagnostics', 'Log gönder');
  String get accountStatusGuest => pick('Guest account', 'Misafir hesap');
  String get accountStatusVerified =>
      pick('Verified account', 'Doğrulanmış hesap');
  String get signOut => pick('Sign out', 'Oturumu kapat');
  String authError(String code) => switch (code) {
    // Conflict/recovery bodies are shown once in the sheet; keep a short
    // secondary line only when the sheet is not already in that mode.
    'ACCOUNT_CONFLICT' => pick(
      'Choose an existing-account sign-in below, or keep guest progress.',
      'Aşağıdan mevcut hesaba giriş yap veya misafir ilerlemesini koru.',
    ),
    'SECURE_STORE_UNAVAILABLE' ||
    'SECURE_STORE_VERIFY_FAILED' ||
    'SECURE_STORE_RECOVERY_FAILED' ||
    'PROVIDER_LINK_RECOVERY_apple' ||
    'PROVIDER_LINK_RECOVERY_google' ||
    'PROVIDER_LINK_RECOVERY_APPLE' ||
    'PROVIDER_LINK_RECOVERY_GOOGLE' ||
    'STALE_CREDENTIAL_RESPONSE' ||
    'RECOVERY_IDENTITY_MISMATCH' ||
    'RECOVERY_PROVIDER_MISMATCH' ||
    'RECOVERY_MARKER_MISSING' ||
    'RECOVERY_NOT_LINKED' => pick(
      'Use the same Apple or Google account to finish restoring this session.',
      'Oturumu tamamlamak için aynı Apple veya Google hesabını kullan.',
    ),
    'RECOVERY_RETRY_LINK' => pick(
      'Your guest session is still active. Continue with Apple or Google to finish linking this account.',
      'Misafir oturumun hâlâ aktif. Bu hesabı bağlamak için Apple veya Google ile devam et.',
    ),
    'PROVIDER_SIGN_IN_CANCELLED' => pick(
      'Sign-in was cancelled.',
      'Oturum açma iptal edildi.',
    ),
    'AUTH_NETWORK_UNAVAILABLE' || 'OFFLINE' => offline,
    'AUTH_UNAVAILABLE' || 'PROVIDER_CONFIG_MISSING' => pick(
      'Sign-in is temporarily unavailable. Try again later.',
      'Oturum açma geçici olarak kullanılamıyor. Daha sonra yeniden dene.',
    ),
    'INVALID_PROVIDER_CHALLENGE' || 'INVALID_PROVIDER_ASSERTION' => pick(
      'Sign-in could not be verified. Try again.',
      'Oturum doğrulanamadı. Yeniden dene.',
    ),
    _ => genericFailure,
  };
  String get chooseDifficulty => pick('Choose a difficulty', 'Zorluk seç');
  String get newPuzzle => pick('New Puzzle', 'Yeni bulmaca');
  String get samePuzzle =>
      pick('Replay Same Puzzle', 'Aynı bulmacayı tekrarla');
  String get changeDifficulty => pick('Change Difficulty', 'Zorluğu değiştir');
  String get practiceDone => pick('Practice complete', 'Pratik tamamlandı');
  String get practiceLocal => pick(
    'Saved on this device only. This is not a verified rank.',
    'Yalnızca bu cihazda durur. Doğrulanmış bir sıralama değildir.',
  );
  String get unranked => pick(
    'You have no verified rank on this board.',
    'Bu tabloda doğrulanmış sıran yok.',
  );
  String get weeklyTab => pick('Weekly', 'Haftalık');
  String get dailyTab => pick('Daily', 'Günlük');
  String get soundSetting => pick('Sound', 'Ses');
  String get hapticsSetting => pick('Haptics', 'Titreşim');
  String get verifiedPlayer => pick('Player', 'Oyuncu');
  String budgetLine(int size, int moves) => pick(
    '$size×$size board, $moves moves',
    '$size×$size tahta, $moves hamle',
  );
  String get gameScore => pick('Game score', 'Oyun puanı');
  String get totalScore => pick('Total', 'Toplam');
  String get nextGame => pick('Next', 'Sonraki');
  String get finishedTitle => pick('Game complete', 'Oyun bitti');
  String get moveLimitEnded => pick(
    'The move limit ended this game.',
    'Hamle hakkı bitince oyun kapandı.',
  );
  String get noMovesEnded => pick(
    'No legal placement remains.',
    'Yerleştirilecek yasal hamle kalmadı.',
  );
  String get gameFinished =>
      pick('This game was closed remotely.', 'Bu oyun uzaktan kapatıldı.');
  String get resultsTitle => pick('Tournament complete', 'Turnuva tamam');
  String get resultsPending => pick(
    'The verified result is not available yet.',
    'Doğrulanmış sonuç henüz yok.',
  );
  String get easy => pick('Easy', 'Kolay');
  String get medium => pick('Medium', 'Orta');
  String get hard => pick('Hard', 'Zor');
  String get all => pick('All', 'Tümü');
  String get you => pick('You', 'Sen');
  String get emptyBoard => pick(
    'No verified scores on this board yet.',
    'Bu tabloda henüz doğrulanmış puan yok.',
  );
  String get notOnPage =>
      pick('Your rank is not on this page.', 'Sıralaman bu sayfada değil.');
  String get provisional => pick('Provisional', 'Geçici');
  String get finalLabel => pick('Final', 'Kesinleşti');
  String get tryAgain => pick('Try again', 'Yeniden dene');
  String get weeklyOverviewUnavailable => pick(
    'Weekly tournament information could not be loaded.',
    'Haftalık turnuva bilgileri yüklenemedi.',
  );
  String get loading => pick('Loading the tournament…', 'Turnuva yükleniyor…');
  String get tournamentSyncing =>
      pick('Updating tournament info…', 'Turnuva bilgileri güncelleniyor…');
  String get tournamentRefreshSuccess =>
      pick('Tournament info updated.', 'Turnuva bilgileri güncellendi.');
  String get cachedTournamentHeadline =>
      pick('Your latest tournament info', 'Son turnuva bilgilerin');
  String get cachedTournamentBody => pick(
    'Showing your latest tournament info.',
    'Son turnuva bilgilerin gösteriliyor.',
  );
  String get connectionUnavailable =>
      pick('No internet connection.', 'İnternet bağlantısı yok.');
  String get noConnection => pick('No connection', 'Bağlantı yok');
  String get boardLoading =>
      pick('Loading verified scores…', 'Doğrulanmış puanlar yükleniyor…');
  String get reference => pick('Reference', 'Referans');
  String get unauthorized => pick(
    'Sign in again to update tournament info.',
    'Turnuva bilgilerini güncellemek için yeniden oturum aç.',
  );
  String get timedOut =>
      pick('Connection timed out.', 'Bağlantı zaman aşımına uğradı.');
  String get offline =>
      pick('No internet connection.', 'İnternet bağlantısı yok.');
  String get writerBlocked => pick(
    "Today's challenge is open in another session. Continue from the session where you started.",
    'Günlük mücadele başka bir oturumda açık. Başladığın oturumdan devam edebilirsin.',
  );
  String get staleBoard => pick(
    'The board changed. Showing the latest position.',
    'Tahta değişti. Güncel konum gösteriliyor.',
  );
  String get couldNotRead => pick(
    'That request could not be read. Try again.',
    'İstek okunamadı. Yeniden dene.',
  );
  String get rateLimited => pick(
    'Too many requests. Wait and retry the same move.',
    'Çok fazla istek. Bekle ve aynı hamleyi dene.',
  );

  /// The day's ranked ruleset needs a newer app; Practice is unaffected.
  String get clientUpgradeRequired => pick(
    'Update Puzzle Duel to play today’s tournament. Practice stays available.',
    'Bugünün turnuvasını oynamak için Puzzle Duel\'i güncelle. Antrenman açık kalır.',
  );

  String get windowClosed => pick(
    'Today’s claim window is closed.',
    'Bugünün kayıt penceresi kapalı.',
  );
  String get rejectedMove => pick(
    'That move was not accepted. Try again.',
    'Hamle kabul edilmedi. Yeniden dene.',
  );
  String get genericFailure =>
      pick('Something went wrong.', 'Bir şeyler ters gitti.');
  String get boardUnreadable =>
      pick('The board could not be shown.', 'Tahta gösterilemedi.');

  String objective(int moves, int size) => pick(
    'Select a piece, then tap a highlighted empty tile. $moves moves left on a $size×$size board.',
    'Bir parça seç, sonra vurgulanan boş kareye dokun. $size×$size tahtada $moves hamle kaldı.',
  );

  String movesLeft(int moves) => pick('$moves left', '$moves kaldı');

  String get movesRemainingCaption => pick('Moves left', 'Hamle kaldı');

  String rankLabel(Object? rank) => pick('Rank $rank', 'Sıra $rank');

  String difficultyOf(String? label) {
    if (label == null || label.isEmpty) return '';
    if (label.startsWith('E')) return easy;
    if (label.startsWith('M')) return medium;
    if (label.startsWith('H')) return hard;
    return label;
  }

  String finishReason(String? reason) {
    return switch (reason) {
      'move_limit_reached' => moveLimitEnded,
      'no_legal_moves' => noMovesEnded,
      _ => gameFinished,
    };
  }

  /// Home/refresh errors must never imply a move was submitted.
  String forTournamentRefreshError(String? code) {
    return switch (code) {
      'TIMEOUT' => timedOut,
      'OFFLINE' => offline,
      'UNAUTHENTICATED' => unauthorized,
      'RANKED_AUTH_REQUIRED' => rankedAuthRequired,
      'GUEST_RECOVERY_REQUIRED' ||
      'REFRESH_EXPIRED' ||
      'REFRESH_REPLAY' ||
      'INVALID_REFRESH' ||
      'PROVIDER_LINK_RECOVERY_apple' ||
      'PROVIDER_LINK_RECOVERY_google' ||
      'PROVIDER_LINK_RECOVERY_APPLE' ||
      'PROVIDER_LINK_RECOVERY_GOOGLE' => sessionRecoveryRequired,
      'REFRESH_UNAVAILABLE' ||
      'AUTH_NETWORK_UNAVAILABLE' => sessionRecoveryTransient,
      'WRITER_NOT_AUTHORIZED' => writerBlocked,
      'VERIFICATION_QUEUE_BUSY' => pick(
        'The server is verifying other games. Try again shortly; your attempt is preserved.',
        'Sunucu diğer oyunları doğruluyor. Biraz sonra yeniden dene; oyun hakkın korunuyor.',
      ),
      'RATE_LIMITED' => pick(
        'Too many tournament requests. Please try again shortly.',
        'Çok fazla turnuva isteği gönderildi. Biraz sonra yeniden dene.',
      ),
      'NOT_FOUND' => pick(
        'Tournament service is not available. Please try again later.',
        'Turnuva servisine ulaşılamıyor. Daha sonra yeniden dene.',
      ),
      'RECOVERY_NOT_ELIGIBLE' => pick(
        'This session cannot resume the challenge. Your progress is preserved.',
        'Bu oturum mücadeleye devam edemiyor. İlerlemen korunuyor.',
      ),
      'WRITER_STILL_ACTIVE' => pick(
        'This challenge is still active on another session. Wait or finish there, then try again.',
        'Bu mücadele başka bir oturumda hâlâ aktif. Orada bitir veya bekle, sonra yeniden dene.',
      ),
      'RECOVERY_PROOF_INVALID' => pick(
        'Device recovery could not be verified. Your progress is preserved.',
        'Cihaz kurtarma doğrulanamadı. İlerlemen korunuyor.',
      ),
      'IDLE_EXPIRED' => pick(
        'Inactivity pause ended. Reopen the challenge to continue — your progress is preserved.',
        'Hareketsizlik süresi doldu. Devam etmek için mücadeleyi yeniden aç — ilerlemen korunuyor.',
      ),
      'HARD_CUTOFF_EXPIRED' => pick(
        'Tournament time limit has passed. Your progress is preserved.',
        'Turnuva süresi doldu. İlerlemen korunuyor.',
      ),
      'WEEKLY_OVERVIEW_UNAVAILABLE' ||
      'AUTH_UNAVAILABLE' => weeklyOverviewUnavailable,
      'CLIENT_UPGRADE_REQUIRED' => clientUpgradeRequired,
      null || '' => genericFailure,
      _ => genericFailure,
    };
  }

  String forError(String? code) {
    return switch (code) {
      'TIMEOUT' => timedOut,
      'OFFLINE' => offline,
      'UNAUTHENTICATED' => unauthorized,
      'RANKED_AUTH_REQUIRED' => rankedAuthRequired,
      'WRITER_NOT_AUTHORIZED' => writerBlocked,
      'STATE_CONFLICT' => staleBoard,
      'MALFORMED_REQUEST' => couldNotRead,
      'VERIFICATION_QUEUE_BUSY' => pick(
        'The server is verifying other games. Try again shortly; your attempt is preserved.',
        'Sunucu diğer oyunları doğruluyor. Biraz sonra yeniden dene; oyun hakkın korunuyor.',
      ),
      'RATE_LIMITED' => rateLimited,
      'CLAIM_WINDOW_CLOSED' => windowClosed,
      'CLIENT_UPGRADE_REQUIRED' => clientUpgradeRequired,
      'IDLE_EXPIRED' => pick(
        'Inactivity pause ended. Reopen the challenge to continue — your progress is preserved.',
        'Hareketsizlik süresi doldu. Devam etmek için mücadeleyi yeniden aç — ilerlemen korunuyor.',
      ),
      'HARD_CUTOFF_EXPIRED' => pick(
        'Tournament time limit has passed. Your progress is preserved.',
        'Turnuva süresi doldu. İlerlemen korunuyor.',
      ),
      'outcome_unknown' => unknownCommand,
      'BOARD_UNREADABLE' => boardUnreadable,
      'ADVANCE_NOT_ELIGIBLE' => pick(
        'The next game is not ready yet. Your progress is preserved.',
        'Sonraki oyun henüz hazır değil. İlerlemen korunuyor.',
      ),
      'IDEMPOTENCY_PAYLOAD_CONFLICT' => pick(
        'This continue request no longer matches the current session. Your progress is preserved.',
        'Bu devam isteği mevcut oturumla eşleşmiyor. İlerlemen korunuyor.',
      ),
      'NO_NEXT_ORDINAL' => pick(
        'There is no next game to open. Your progress is preserved.',
        'Açılacak sonraki oyun yok. İlerlemen korunuyor.',
      ),
      'STALE_WRITER' => pick(
        'This device is no longer the active writer. Reopen the challenge to continue.',
        'Bu cihaz artık aktif yazar değil. Devam etmek için mücadeleyi yeniden aç.',
      ),
      null || '' => genericFailure,
      _ => genericFailure,
    };
  }

  String categoryLabel(String category) {
    return switch (category) {
      'EASY' => easy,
      'MEDIUM' => medium,
      'HARD' => hard,
      'ALL' => all,
      _ => category,
    };
  }

  String groupedScore(int value) {
    final raw = value.abs().toString();
    final buffer = StringBuffer(value < 0 ? '-' : '');
    for (var index = 0; index < raw.length; index++) {
      if (index > 0 && (raw.length - index) % 3 == 0) {
        buffer.write(isTurkish ? '.' : ',');
      }
      buffer.write(raw[index]);
    }
    return buffer.toString();
  }

  String weekRange(String start) => _formatRange(start, isTurkish);

  String dayLabel(String day) => _formatDay(day, isTurkish);

  String get tutorialSkip => pick('Skip', 'Atla');
  String tutorialProgress(int step, int total) =>
      pick('$step / $total', '$step / $total');
  String get tutorialSelectGreen =>
      pick('Select the green piece.', 'Yeşil taşı seç.');
  String get tutorialTapGlow =>
      pick('Tap the glowing cell.', 'Parlayan hücreye dokun.');
  String get tutorialSelectCombo =>
      pick('Select the green piece for a combo.', 'Combo için yeşil taşı seç.');
  String get tutorialWatchArrows => pick(
    'Watch the arrows slide the piece home.',
    'Oklar taşı hedefe kaydırır.',
  );
  String get tutorialSelectFinale => pick(
    'Select the purple diamond for the finale.',
    'Final için mor elması seç.',
  );
  String get tutorialExplainFirst => pick(
    'You matched three pieces and triggered your first explosion!',
    'Üç taşı eşleştirerek ilk patlamanı gerçekleştirdin!',
  );
  String get tutorialExplainChain => pick(
    'Great! Your first explosion created another match.',
    'Harika! İlk patlamanın ardından yeni bir eşleşme daha oluştu.',
  );
  String get tutorialExplainAdvanced => pick(
    'Amazing! Chain explosions raised your combo level!',
    'Muhteşem! Zincirleme patlamalarla combo seviyeni yükselttin!',
  );
  String get tutorialExplainResolved =>
      pick('Your move resolved on the board.', 'Hamlen tahtada çözüldü.');
  String get tutorialContinue => pick('CONTINUE', 'DEVAM');
  String get tutorialReadyTitle => pick('You’re ready!', 'Hazırsın!');
  String get tutorialReadyBody => pick(
    'Match pieces, make combos, and discover new chances.',
    'Taşları eşleştir, combo yap ve yeni fırsatları keşfet.',
  );
  String get tutorialStartPractice => pick('Start Practice', 'Pratiğe başla');
  String get tutorialHowToPlay => pick('How to Play', 'Nasıl Oynanır?');
  String get tutorialHowToPlayBody => pick(
    'Replay the three guided moves.',
    'Üç yönlendirilmiş hamleyi yeniden oyna.',
  );
}

const _englishMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _turkishMonths = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

DateTime? _utcDay(String value) {
  final parts = value.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final parsed = DateTime.utc(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    return null;
  }
  return parsed;
}

String _monthName(int month, bool turkish) {
  return (turkish ? _turkishMonths : _englishMonths)[month - 1];
}

String _formatDay(String value, bool turkish) {
  final day = _utcDay(value);
  if (day == null) return value;
  return '${day.day} ${_monthName(day.month, turkish)} ${day.year}';
}

String _formatRange(String start, bool turkish) {
  final first = _utcDay(start);
  if (first == null) return start;
  final last = first.add(const Duration(days: 6));
  if (first.month == last.month && first.year == last.year) {
    return '${first.day}–${last.day} ${_monthName(first.month, turkish)} ${first.year}';
  }
  if (first.year == last.year) {
    return '${first.day} ${_monthName(first.month, turkish)}–${last.day} ${_monthName(last.month, turkish)} ${first.year}';
  }
  return '${_formatDay(start, turkish)}–${last.day} ${_monthName(last.month, turkish)} ${last.year}';
}

final class TournamentCopyDelegate
    extends LocalizationsDelegate<TournamentCopy> {
  const TournamentCopyDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<TournamentCopy> load(Locale locale) async => TournamentCopy(locale);

  @override
  bool shouldReload(covariant TournamentCopyDelegate old) => false;
}
