import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

void main() {
  test('rankedAuthRequired EN/TR are concise auth CTAs (no free/paid)', () {
    final en = TournamentCopy(const Locale('en'));
    final tr = TournamentCopy(const Locale('tr'));

    expect(en.rankedAuthRequired, 'Sign in to enter the tournament.');
    expect(tr.rankedAuthRequired, 'Turnuvaya katılmak için oturum açmalısın.');

    for (final copy in [en.rankedAuthRequired, tr.rankedAuthRequired]) {
      final lower = copy.toLowerCase();
      expect(lower.contains('free'), isFalse);
      expect(lower.contains('paid'), isFalse);
      expect(lower.contains('ücretsiz'), isFalse);
      expect(lower.contains('ücret'), isFalse);
      expect(lower.contains('practice remains'), isFalse);
      expect(lower.contains('pratik ücretsiz'), isFalse);
    }
  });

  test('guest Home invite copy stays approved and non-monetized', () {
    final en = TournamentCopy(const Locale('en'));
    final tr = TournamentCopy(const Locale('tr'));

    expect(
      en.guestTournamentBody,
      'Sign in with Apple or Google to enter the tournament.',
    );
    expect(
      tr.guestTournamentBody,
      'Turnuvaya katılmak için Apple veya Google hesabınla oturum aç.',
    );
    expect(en.guestTournamentHeadline, 'Join tournament');
    expect(tr.guestTournamentHeadline, 'Turnuvaya katıl');
  });

  test('auth gate copy map resolves RANKED_AUTH_REQUIRED to new strings', () {
    final en = TournamentCopy(const Locale('en'));
    final tr = TournamentCopy(const Locale('tr'));
    expect(
      en.forTournamentRefreshError('RANKED_AUTH_REQUIRED'),
      en.rankedAuthRequired,
    );
    expect(
      tr.forTournamentRefreshError('RANKED_AUTH_REQUIRED'),
      tr.rankedAuthRequired,
    );
  });

  test('new claim capacity error is localized and actionable', () {
    final en = TournamentCopy(const Locale('en'));
    final tr = TournamentCopy(const Locale('tr'));
    for (final copy in [en, tr]) {
      expect(copy.forError('VERIFICATION_QUEUE_BUSY'), isNot(copy.genericFailure));
      expect(copy.forTournamentRefreshError('VERIFICATION_QUEUE_BUSY'), isNot(copy.genericFailure));
    }
    expect(tr.forError('VERIFICATION_QUEUE_BUSY'), isNot(en.forError('VERIFICATION_QUEUE_BUSY')));
  });

  test('IDLE_EXPIRED and HARD_CUTOFF_EXPIRED TR/EN preserve progress', () {
    final en = TournamentCopy(const Locale('en'));
    final tr = TournamentCopy(const Locale('tr'));
    expect(
      en.forTournamentRefreshError('IDLE_EXPIRED'),
      contains('progress is preserved'),
    );
    expect(
      tr.forTournamentRefreshError('IDLE_EXPIRED'),
      contains('ilerlemen korunuyor'),
    );
    expect(
      en.forTournamentRefreshError('HARD_CUTOFF_EXPIRED'),
      contains('progress is preserved'),
    );
    expect(
      tr.forTournamentRefreshError('HARD_CUTOFF_EXPIRED'),
      contains('İlerlemen korunuyor'),
    );
    expect(en.forError('IDLE_EXPIRED'), contains('progress is preserved'));
    expect(tr.forError('HARD_CUTOFF_EXPIRED'), contains('İlerlemen korunuyor'));
  });

  test(
    'advance rejection copy is localized and never claims a move failed',
    () {
      final en = TournamentCopy(const Locale('en'));
      final tr = TournamentCopy(const Locale('tr'));
      for (final code in [
        'ADVANCE_NOT_ELIGIBLE',
        'IDEMPOTENCY_PAYLOAD_CONFLICT',
        'NO_NEXT_ORDINAL',
        'STALE_WRITER',
      ]) {
        expect(tr.forError(code), isNot(tr.rejectedMove));
        expect(en.forError(code), isNot(en.rejectedMove));
        expect(tr.forError(code), isNot(tr.genericFailure));
        expect(tr.forError(code), isNot(en.forError(code)));
        expect(tr.forError(code).toLowerCase(), isNot(contains('move')));
        expect(tr.forError(code), isNot(contains('Something went wrong')));
      }
      expect(
        tr.forError('IDEMPOTENCY_PAYLOAD_CONFLICT'),
        contains('İlerlemen korunuyor'),
      );
      expect(
        tr.forError('ADVANCE_NOT_ELIGIBLE'),
        contains('Sonraki oyun henüz hazır değil'),
      );
    },
  );
}
