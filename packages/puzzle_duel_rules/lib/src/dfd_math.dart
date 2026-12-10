part of '../puzzle_duel_rules.dart';

/// Floating-point provider for the Dynamic Fun Director selection model.
///
/// Practice candidate E keeps [_platformDfdMath] (host `dart:math`, the
/// owner-approved behavior). Ranked Tournament uses [canonicalDfdMath]
/// (`dfd-math.v1`): fdlibm 5.3 `exp`/`log` built from IEEE-754 basic
/// operations only, so Dart and TypeScript produce identical bits on every
/// platform. Host libm results differ by one ULP for some inputs.
abstract final class DfdMath {
  const DfdMath();

  String get id;

  double exp(double x);

  double log(double x);

  /// `0.72^age` for `age` in `0..kDynamicFunFatigueHistory-1`.
  double fatigueWeight(int age);

  /// Quantized `ln(1+k)/ln(6)` milli utility for `k` in `0..5`.
  int comboUtilityMilli(int k);
}

final class _PlatformDfdMath extends DfdMath {
  const _PlatformDfdMath();

  @override
  String get id => 'platform';

  @override
  double exp(double x) => math.exp(x);

  @override
  double log(double x) => math.log(x);

  @override
  double fatigueWeight(int age) => math.pow(0.72, age).toDouble();

  @override
  int comboUtilityMilli(int k) {
    final g = math.log(1 + k) / math.log(6);
    return _clampMilli((g * kDynFunScale).round());
  }
}

const DfdMath _platformDfdMath = _PlatformDfdMath();

/// Canonical numeric identity bound into ranked Tournament contracts.
const String kDfdCanonicalMathV1 = 'dfd-math.v1';

final class _CanonicalDfdMath extends DfdMath {
  const _CanonicalDfdMath();

  @override
  String get id => kDfdCanonicalMathV1;

  @override
  double exp(double x) => fdlibmExp(x);

  @override
  double log(double x) => fdlibmLog(x);

  @override
  double fatigueWeight(int age) {
    if (age < 0 || age >= _fatigueWeightBits.length) {
      throw RangeError.range(age, 0, _fatigueWeightBits.length - 1, 'age');
    }
    return _fromBits(_fatigueWeightBits[age]);
  }

  @override
  int comboUtilityMilli(int k) {
    if (k < 0 || k >= _comboUtilityMilli.length) {
      throw RangeError.range(k, 0, _comboUtilityMilli.length - 1, 'k');
    }
    return _comboUtilityMilli[k];
  }
}

const DfdMath canonicalDfdMath = _CanonicalDfdMath();

/// IEEE-754 bit patterns of `0.72^age` (age 0..7).
const List<int> _fatigueWeightBits = [
  0x3FF0000000000000,
  0x3FE70A3D70A3D70A,
  0x3FE096BB98C7E282,
  0x3FD7E34B945308BB,
  0x3FD133033797F1CE,
  0x3FC8C4568D7EA3E1,
  0x3FC1D50B1E32388D,
  0x3FB9ADA99C1F5BAC,
];

/// `round(1000 * ln(1+k) / ln(6))` for k = 0..5.
const List<int> _comboUtilityMilli = [0, 387, 613, 774, 898, 1000];

/// Natural log of 2 (`0x3FE62E42FEFA39EF`), identical to `math.ln2`.
const double kDfdLn2 = 0.6931471805599453;

double _fromBits(int bits) {
  final data = ByteData(8)..setUint64(0, bits);
  return data.getFloat64(0);
}

int _hiWord(double x) {
  final data = ByteData(8)..setFloat64(0, x);
  return data.getUint32(0);
}

int _loWord(double x) {
  final data = ByteData(8)..setFloat64(0, x);
  return data.getUint32(4);
}

double _withHiWord(double x, int hi) {
  final data = ByteData(8)..setFloat64(0, x);
  data.setUint32(0, hi & 0xFFFFFFFF);
  return data.getFloat64(0);
}

int _toInt32(int v) {
  final masked = v & 0xFFFFFFFF;
  return masked >= 0x80000000 ? masked - 0x100000000 : masked;
}

final double _expHuge = _fromBits(0x7E37E43C8800759C); // 1.0e+300
final double _expTwom1000 = _fromBits(0x0170000000000000);
final double _expOThreshold = _fromBits(0x40862E42FEFA39EF);
final double _expUThreshold = _fromBits(0xC0874910D52D3051);
final double _ln2Hi = _fromBits(0x3FE62E42FEE00000);
final double _ln2Lo = _fromBits(0x3DEA39EF35793C76);
final double _invLn2 = _fromBits(0x3FF71547652B82FE);
final double _p1 = _fromBits(0x3FC555555555553E);
final double _p2 = _fromBits(0xBF66C16C16BEBD93);
final double _p3 = _fromBits(0x3F11566AAF25DE2C);
final double _p4 = _fromBits(0xBEBBBD41C5D26BF1);
final double _p5 = _fromBits(0x3E66376972BEA4D0);

/// fdlibm 5.3 `__ieee754_exp` (e_exp.c), bit-exact, no fused multiply-add.
double fdlibmExp(double input) {
  var x = input;
  var hx = _hiWord(x);
  final xsb = (hx >> 31) & 1;
  hx &= 0x7FFFFFFF;

  if (hx >= 0x40862E42) {
    if (hx >= 0x7FF00000) {
      if (((hx & 0xFFFFF) | _loWord(x)) != 0) return x + x;
      return xsb == 0 ? x : 0.0;
    }
    if (x > _expOThreshold) return _expHuge * _expHuge;
    if (x < _expUThreshold) return _expTwom1000 * _expTwom1000;
  }

  var hi = 0.0;
  var lo = 0.0;
  var k = 0;
  if (hx > 0x3FD62E42) {
    if (hx < 0x3FF0A2B2) {
      hi = xsb == 0 ? x - _ln2Hi : x + _ln2Hi;
      lo = xsb == 0 ? _ln2Lo : -_ln2Lo;
      k = 1 - xsb - xsb;
    } else {
      k = (_invLn2 * x + (xsb == 0 ? 0.5 : -0.5)).truncate();
      final t = k.toDouble();
      hi = x - t * _ln2Hi;
      lo = t * _ln2Lo;
    }
    x = hi - lo;
  } else if (hx < 0x3E300000) {
    if (_expHuge + x > 1.0) return 1.0 + x;
  } else {
    k = 0;
  }

  final t = x * x;
  final c = x - t * (_p1 + t * (_p2 + t * (_p3 + t * (_p4 + t * _p5))));
  if (k == 0) return 1.0 - ((x * c) / (c - 2.0) - x);
  final y = 1.0 - ((lo - (x * c) / (2.0 - c)) - hi);
  if (k >= -1021) {
    return _withHiWord(y, _hiWord(y) + (k << 20));
  }
  return _withHiWord(y, _hiWord(y) + ((k + 1000) << 20)) * _expTwom1000;
}

final double _two54 = _fromBits(0x4350000000000000);
final double _lg1 = _fromBits(0x3FE5555555555593);
final double _lg2 = _fromBits(0x3FD999999997FA04);
final double _lg3 = _fromBits(0x3FD2492494229359);
final double _lg4 = _fromBits(0x3FCC71C51D8E78AF);
final double _lg5 = _fromBits(0x3FC7466496CB03DE);
final double _lg6 = _fromBits(0x3FC39A09D078C69F);
final double _lg7 = _fromBits(0x3FC2F112DF3E5244);
final double _oneThird = _fromBits(0x3FD5555555555555);

/// fdlibm 5.3 `__ieee754_log` (e_log.c), bit-exact, no fused multiply-add.
double fdlibmLog(double input) {
  var x = input;
  var hx = _toInt32(_hiWord(x));
  final lx = _loWord(x);

  var k = 0;
  if (hx < 0x00100000) {
    if (((hx & 0x7FFFFFFF) | lx) == 0) return double.negativeInfinity;
    if (hx < 0) return double.nan;
    k -= 54;
    x *= _two54;
    hx = _toInt32(_hiWord(x));
  }
  if (hx >= 0x7FF00000) return x + x;
  k += (hx >> 20) - 1023;
  hx &= 0x000FFFFF;
  final i0 = (hx + 0x95F64) & 0x100000;
  x = _withHiWord(x, hx | (i0 ^ 0x3FF00000));
  k += i0 >> 20;
  final f = x - 1.0;
  if ((0x000FFFFF & (2 + hx)) < 3) {
    if (f == 0.0) {
      if (k == 0) return 0.0;
      final dk = k.toDouble();
      return dk * _ln2Hi + dk * _ln2Lo;
    }
    final r = f * f * (0.5 - _oneThird * f);
    if (k == 0) return f - r;
    final dk = k.toDouble();
    return dk * _ln2Hi - ((r - dk * _ln2Lo) - f);
  }
  final s = f / (2.0 + f);
  final dk = k.toDouble();
  final z = s * s;
  var i = hx - 0x6147A;
  final w = z * z;
  final j = 0x6B851 - hx;
  final t1 = w * (_lg2 + w * (_lg4 + w * _lg6));
  final t2 = z * (_lg1 + w * (_lg3 + w * (_lg5 + w * _lg7)));
  i |= j;
  final r = t2 + t1;
  if (i > 0) {
    final hfsq = 0.5 * f * f;
    if (k == 0) return f - (hfsq - s * (hfsq + r));
    return dk * _ln2Hi - ((hfsq - (s * (hfsq + r) + dk * _ln2Lo)) - f);
  }
  if (k == 0) return f - s * (f - r);
  return dk * _ln2Hi - ((s * (f - r) - dk * _ln2Lo) - f);
}
