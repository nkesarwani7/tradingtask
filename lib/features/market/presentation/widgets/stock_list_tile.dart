import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/stock.dart';
import '../../domain/repositories/market_repository.dart';
import 'live_price_view.dart';

/// One stock row: symbol and company name on the left, live price on the
/// right. The symbol and name never rebuild; only the price part does.
class StockListTile extends StatelessWidget {
  const StockListTile({
    super.key,
    required this.stock,
    required this.marketRepository,
    this.onTap,
    this.actions = const [],
  });

  final Stock stock;
  final MarketRepository marketRepository;
  final VoidCallback? onTap;

  /// Extra buttons shown after the price, e.g. remove and drag handle.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      title: Text(
        stock.symbol,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        stock.name,
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LivePriceView(
            marketRepository: marketRepository,
            symbol: stock.symbol,
          ),
          ...actions,
        ],
      ),
    );
  }
}
