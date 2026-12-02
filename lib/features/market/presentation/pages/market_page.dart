import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../di/injection.dart';
import '../../domain/repositories/market_repository.dart';
import '../widgets/stock_list_tile.dart';

/// Lists every available stock with its live price.
///
/// There is no BLoC here: the stock list never changes, and live prices come
/// straight from the shared MarketRepository through each row's
/// LivePriceView, so only the row whose price changed is rebuilt.
class MarketPage extends StatelessWidget {
  const MarketPage({super.key});

  @override
  Widget build(BuildContext context) {
    final marketRepository = sl<MarketRepository>();
    final stocks = marketRepository.stocks;

    return Scaffold(
      appBar: AppBar(title: const Text('Market')),
      body: ListView.separated(
        itemCount: stocks.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final stock = stocks[index];
          return StockListTile(
            key: ValueKey(stock.symbol),
            stock: stock,
            marketRepository: marketRepository,
            onTap: () => context.pushNamed(
              RouteNames.stockDetail,
              pathParameters: {'symbol': stock.symbol},
            ),
          );
        },
      ),
    );
  }
}
