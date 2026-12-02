import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';
import '../../../../di/injection.dart';
import '../../../portfolio/domain/entities/order.dart';
import '../../domain/entities/stock.dart';
import '../../domain/repositories/market_repository.dart';
import '../widgets/live_price_view.dart';

/// Details and live price of one stock, with Buy and Sell buttons that open
/// the trade ticket. The symbol comes from the route, e.g. /stock/TCS.
class StockDetailPage extends StatelessWidget {
  const StockDetailPage({super.key, required this.symbol});

  final String symbol;

  @override
  Widget build(BuildContext context) {
    final marketRepository = sl<MarketRepository>();
    final stock = _findStock(marketRepository.stocks);

    if (stock == null) {
      return Scaffold(
        appBar: AppBar(title: Text(symbol)),
        body: const Center(child: Text('Stock not found')),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(stock.symbol)),
      bottomNavigationBar: _TradeButtons(symbol: stock.symbol),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stock.name,
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            LivePriceView(
              marketRepository: marketRepository,
              symbol: stock.symbol,
              large: true,
            ),
            const SizedBox(height: 24),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Previous close'),
              trailing: Text(
                formatRupees(stock.previousClosePaise),
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Stock? _findStock(List<Stock> stocks) {
    for (final stock in stocks) {
      if (stock.symbol == symbol) return stock;
    }
    return null;
  }
}

class _TradeButtons extends StatelessWidget {
  const _TradeButtons({required this.symbol});

  final String symbol;

  void _openTicket(BuildContext context, OrderSide side) {
    context.pushNamed(
      RouteNames.tradeTicket,
      pathParameters: {'symbol': symbol},
      queryParameters: {'side': side.name},
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.positive,
                  foregroundColor: AppColors.onPrimary,
                ),
                onPressed: () => _openTicket(context, OrderSide.buy),
                child: const Text('Buy'),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.negative,
                  foregroundColor: AppColors.onPrimary,
                ),
                onPressed: () => _openTicket(context, OrderSide.sell),
                child: const Text('Sell'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
