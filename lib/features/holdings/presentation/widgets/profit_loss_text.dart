import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';

/// A profit or loss with its percentage, e.g. "+₹12.50 (+0.42%)": green for
/// a profit, red for a loss, grey when there is neither.
class ProfitLossText extends StatelessWidget {
  const ProfitLossText({
    super.key,
    required this.profitLossPaise,
    required this.basisPoints,
    this.style,
  });

  final int profitLossPaise;

  /// The profit or loss as a percentage, in basis points (125 = 1.25 %).
  final int basisPoints;

  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final amount = formatRupees(profitLossPaise, showPlus: true);
    final percent = formatPercent(basisPoints, showPlus: true);
    return Text(
      '$amount ($percent)',
      style: (style ?? const TextStyle()).copyWith(color: _color()),
    );
  }

  Color _color() {
    if (profitLossPaise > 0) return AppColors.positive;
    if (profitLossPaise < 0) return AppColors.negative;
    return AppColors.textSecondary;
  }
}
