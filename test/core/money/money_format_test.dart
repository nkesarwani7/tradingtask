import 'package:flutter_test/flutter_test.dart';
import 'package:tradingtask/core/money/money_format.dart';

void main() {
  group('formatRupees', () {
    test('uses Indian digit grouping', () {
      expect(formatRupees(0), '₹0.00');
      expect(formatRupees(5), '₹0.05');
      expect(formatRupees(99905), '₹999.05');
      expect(formatRupees(100000), '₹1,000.00');
      expect(formatRupees(10000000), '₹1,00,000.00');
      expect(formatRupees(100000000), '₹10,00,000.00');
      expect(formatRupees(123456789), '₹12,34,567.89');
      expect(formatRupees(12345678900), '₹12,34,56,789.00');
    });

    test('shows a minus sign, and a plus sign when asked', () {
      expect(formatRupees(-123456789), '-₹12,34,567.89');
      expect(formatRupees(500, showPlus: true), '+₹5.00');
      expect(formatRupees(0, showPlus: true), '₹0.00');
    });
  });

  group('formatPercent', () {
    test('formats basis points with two decimals', () {
      expect(formatPercent(125), '1.25%');
      expect(formatPercent(-5), '-0.05%');
      expect(formatPercent(1000, showPlus: true), '+10.00%');
      expect(formatPercent(0, showPlus: true), '0.00%');
    });
  });
}
