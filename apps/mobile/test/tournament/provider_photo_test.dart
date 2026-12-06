import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';

void main() {
  test('provider photo URL allowlist rejects unsafe hosts and schemes', () {
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl(
        'https://lh3.googleusercontent.com/a/ok',
      ),
      isTrue,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl('http://lh3.googleusercontent.com/a/ok'),
      isFalse,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl('https://evil.example/a.png'),
      isFalse,
    );
    expect(
      ProviderPhoto.isAllowedProviderPhotoUrl(
        'https://user:pass@lh3.googleusercontent.com/a/ok',
      ),
      isFalse,
    );
    expect(ProviderPhoto.isAllowedProviderPhotoUrl(null), isFalse);
  });
}
