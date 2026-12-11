/// Local PCG32 copy for gen-001.v2 (identical GEN-01 algorithm; not host Random).
library;

final class V4Pcg32 {
  V4Pcg32();

  static final BigInt _mask64 = (BigInt.one << 64) - BigInt.one;
  static final BigInt _mask32 = (BigInt.one << 32) - BigInt.one;
  static final BigInt _mult = BigInt.parse('6364136223846793005');
  static final BigInt _inc = BigInt.parse('1442695040664678687');
  static final BigInt two32 = BigInt.parse('4294967296');

  BigInt _state = BigInt.zero;

  void _step() {
    _state = (_state * _mult + _inc) & _mask64;
  }

  void seed32(int seed) {
    if (seed < 0 || seed > 4294967295) {
      throw ArgumentError.value(seed, 'seed');
    }
    _state = BigInt.zero;
    _step();
    _state = (_state + BigInt.from(seed)) & _mask64;
    _step();
  }

  int nextU32() {
    final oldstate = _state;
    _step();
    final xorshifted = (((oldstate >> 18) ^ oldstate) >> 27) & _mask32;
    final rot = (oldstate >> 59).toInt();
    return _rotr32(xorshifted.toInt(), rot);
  }

  int randBound(int n) {
    if (n < 1 || n > 4294967296) {
      throw ArgumentError.value(n, 'n');
    }
    if (n == 4294967296) return nextU32();
    final limit = (two32 ~/ BigInt.from(n)) * BigInt.from(n);
    while (true) {
      final u = nextU32();
      if (BigInt.from(u) < limit) return u % n;
    }
  }

  static int _rotr32(int x, int r) {
    final value = x & 0xffffffff;
    final rot = r & 31;
    return ((value >> rot) | (value << ((32 - rot) & 31))) & 0xffffffff;
  }
}
