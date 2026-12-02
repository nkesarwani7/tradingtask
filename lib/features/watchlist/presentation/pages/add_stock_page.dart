import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../di/injection.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../../domain/entities/watchlist.dart';
import '../bloc/watchlist_bloc.dart';
import '../bloc/watchlist_event.dart';
import '../bloc/watchlist_state.dart';

/// Stock picker for one watchlist. The target watchlist comes from the route
/// (/watchlist/add-stock/:watchlistId), so stocks are always added to that
/// watchlist, even if another one is selected on the watchlist page.
///
/// Uses the same WatchlistBloc as the watchlist page (provided by the route).
class AddStockPage extends StatelessWidget {
  const AddStockPage({super.key, required this.watchlistId});

  final String watchlistId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WatchlistBloc, WatchlistState>(
      builder: (context, state) {
        final watchlist = _findWatchlist(state.watchlists);

        if (state.status != WatchlistStatus.success) {
          return Scaffold(
            appBar: AppBar(title: const Text('Add stocks')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        if (watchlist == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Add stocks')),
            body: const Center(child: Text('Watchlist not found')),
          );
        }

        final stocks = sl<MarketRepository>().stocks;
        return Scaffold(
          appBar: AppBar(title: Text('Add to ${watchlist.name}')),
          body: ListView.separated(
            itemCount: stocks.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final stock = stocks[index];
              final alreadyAdded = watchlist.contains(stock.symbol);
              return ListTile(
                key: ValueKey(stock.symbol),
                // A stock that is already in the watchlist cannot be tapped,
                // so it can never be added twice.
                enabled: !alreadyAdded,
                title: Text(
                  stock.symbol,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(stock.name),
                trailing: alreadyAdded
                    ? const Icon(Icons.check_circle, color: AppColors.positive)
                    : const Icon(
                        Icons.add_circle_outline,
                        color: AppColors.primary,
                      ),
                onTap: () => context.read<WatchlistBloc>().add(
                  WatchlistStockAdded(
                    watchlistId: watchlistId,
                    symbol: stock.symbol,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Watchlist? _findWatchlist(List<Watchlist> watchlists) {
    for (final watchlist in watchlists) {
      if (watchlist.id == watchlistId) return watchlist;
    }
    return null;
  }
}
