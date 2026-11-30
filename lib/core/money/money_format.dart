// Money is stored everywhere as an `int` number of paise (₹1 = 100 paise),
// so calculations are always exact. These functions only format values
// for display.

/// Formats paise as rupees with Indian digit grouping.
/// Example: 123456789 → "₹12,34,567.89".
String formatRupees(int paise, {bool showPlus = false}) {
  final absolutePaise = paise.abs();
  final rupees = _groupIndianDigits(absolutePaise ~/ 100);
  final remainingPaise = (absolutePaise % 100).toString().padLeft(2, '0');
  return '${_sign(paise, showPlus)}₹$rupees.$remainingPaise';
}

/// Formats basis points (1 bp = 0.01 %) as a percentage.
/// Example: 125 → "1.25%".
String formatPercent(int basisPoints, {bool showPlus = false}) {
  final absolute = basisPoints.abs();
  final whole = absolute ~/ 100;
  final decimals = (absolute % 100).toString().padLeft(2, '0');
  return '${_sign(basisPoints, showPlus)}$whole.$decimals%';
}

String _sign(int value, bool showPlus) {
  if (value < 0) return '-';
  if (value > 0 && showPlus) return '+';
  return '';
}

/// Indian grouping: the last three digits, then groups of two.
/// Example: 1234567 → "12,34,567".
String _groupIndianDigits(int number) {
  final digits = number.toString();
  if (digits.length <= 3) return digits;

  final lastThree = digits.substring(digits.length - 3);
  var remaining = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (remaining.length > 2) {
    groups.insert(0, remaining.substring(remaining.length - 2));
    remaining = remaining.substring(0, remaining.length - 2);
  }
  groups.insert(0, remaining);
  return '${groups.join(',')},$lastThree';
}
