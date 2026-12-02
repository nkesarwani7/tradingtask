import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';
import '../../domain/entities/quote.dart';
import '../../domain/repositories/market_repository.dart';
import 'live_quote_builder.dart';

/// Live price of one stock: last traded price, and the change since the
/// previous close in rupees and percent, e.g. "+₹12.50 (+0.42%)".
///
/// Only this widget rebuilds when the stock's price changes.
class LivePriceView extends StatelessWidget {
  const LivePriceView({
    super.key,
    required this.marketRepository,
    required this.symbol,
    this.large = false,
  });

  final MarketRepository marketRepository;
  final String symbol;

  /// Large, left-aligned text for the stock detail page. Small, right-aligned
  /// text for list rows.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LiveQuoteBuilder(
      marketRepository: marketRepository,
      symbol: symbol,
      builder: (context, quote) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: large
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.end,
          children: [
            Text(
              formatRupees(quote.pricePaise),
              style: large ? textTheme.headlineMedium : textTheme.titleMedium,
            ),
            Text(
              _changeText(quote),
              style: (large ? textTheme.titleMedium : textTheme.bodySmall)
                  ?.copyWith(color: changeColor(quote.changePaise)),
            ),
          ],
        );
      },
    );
  }

  String _changeText(Quote quote) {
    final change = formatRupees(quote.changePaise, showPlus: true);
    final percent = formatPercent(quote.changeBasisPoints, showPlus: true);
    return '$change ($percent)';
  }

  /// Green when the price is up, red when down, grey when unchanged.
  static Color changeColor(int changePaise) {
    if (changePaise > 0) return AppColors.positive;
    if (changePaise < 0) return AppColors.negative;
    return AppColors.textSecondary;
  }
}
