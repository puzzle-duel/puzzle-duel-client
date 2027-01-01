/// PZD-79 score-based Wombo XP estimate; only a verified receipt grants XP.
int womboXpForScore(int score) {
  if (score < 0 || score > 9007199254740991) {
    throw RangeError('WOMBO_SCORE_INVALID');
  }
  return score ~/ 10000 + (score % 10000 >= 5000 ? 1 : 0);
}
