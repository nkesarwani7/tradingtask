import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../../../market/presentation/widgets/live_quote_builder.dart';
import '../../../portfolio/domain/entities/holding.dart';
import 'profit_loss_text.dart';

/// One holding. The left side (symbol, name, quantity, average price) only
/// changes with a trade. The right side (current value, profit/loss and LTP)
/// is inside LiveQuoteBuilder, so only it rebuilds when this stock's price
/// changes.
class HoldingListTile extends StatelessWidget {
  const HoldingListTile({
    super.key,
    required this.holding,
    required this.name,
    required this.marketRepository,
    this.onTap,
  });

  final Holding holding;

  /// The company name, e.g. "Tata Consultancy Services".
  final String name;
  final MarketRepository marketRepository;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      onTap: onTap,
      isThreeLine: true,
      title: Text(
        holding.symbol,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '$name\nQty ${holding.quantity} · '
        'Avg ${formatRupees(holding.averagePricePaise)}',
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      trailing: LiveQuoteBuilder(
        marketRepository: marketRepository,
        symbol: holding.symbol,
        builder: (context, quote) {
          final pricePaise = quote.pricePaise;
          return Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatRupees(holding.currentValuePaise(pricePaise)),
                style: textTheme.titleMedium,
              ),
              ProfitLossText(
                profitLossPaise: holding.profitLossPaise(pricePaise),
                basisPoints: holding.profitLossBasisPoints(pricePaise),
                style: textTheme.bodySmall,
              ),
              Text(
                'LTP ${formatRupees(pricePaise)}',
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
