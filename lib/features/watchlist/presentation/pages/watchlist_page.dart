import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../di/injection.dart';
import '../../../market/domain/entities/stock.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../../../market/presentation/widgets/stock_list_tile.dart';
import '../../domain/entities/watchlist.dart';
import '../bloc/watchlist_bloc.dart';
import '../bloc/watchlist_event.dart';
import '../bloc/watchlist_state.dart';
import '../widgets/watchlist_name_dialog.dart';

/// Shows the selected watchlist with live prices, and lets the user switch,
/// create, rename and delete watchlists and add, remove and reorder stocks.
///
/// The WatchlistBloc is provided by the watchlist route (see app_router.dart),
/// so this page and the stock picker share the same instance.
/// Prices never go through the bloc: each row's LivePriceView listens to the
/// MarketRepository directly, so a price change rebuilds only that price.
class WatchlistPage extends StatelessWidget {
  const WatchlistPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WatchlistBloc, WatchlistState>(
      listenWhen: (previous, current) =>
          current.errorMessage != null &&
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(state.errorMessage!)));
      },
      builder: (context, state) {
        final selected = state.selectedWatchlist;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Watchlist'),
            actions: [
              IconButton(
                tooltip: 'New watchlist',
                icon: const Icon(Icons.add),
                onPressed: () => _createWatchlist(context),
              ),
              if (selected != null) _WatchlistMenu(watchlist: selected),
            ],
          ),
          body: _buildBody(context, state),
          floatingActionButton: selected == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _openStockPicker(context, selected),
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Add stock'),
                ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, WatchlistState state) {
    if (state.status == WatchlistStatus.initial ||
        state.status == WatchlistStatus.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.status == WatchlistStatus.failure) {
      return Center(child: Text(state.errorMessage ?? 'Something went wrong'));
    }

    final selected = state.selectedWatchlist;
    if (selected == null) {
      return _EmptyMessage(
        icon: Icons.bookmarks_outlined,
        message: 'No watchlists yet',
        actionLabel: 'Create Watchlist',
        onAction: () => _createWatchlist(context),
      );
    }

    return Column(
      children: [
        _WatchlistChips(watchlists: state.watchlists, selectedId: selected.id),
        const Divider(height: 1),
        Expanded(
          child: selected.symbols.isEmpty
              ? _EmptyMessage(
                  icon: Icons.playlist_add,
                  message: 'No stocks in this watchlist',
                  actionLabel: 'Add stocks',
                  onAction: () => _openStockPicker(context, selected),
                )
              : _StockList(watchlist: selected),
        ),
      ],
    );
  }

  Future<void> _createWatchlist(BuildContext context) async {
    final bloc = context.read<WatchlistBloc>();
    final name = await showWatchlistNameDialog(
      context,
      title: 'New watchlist',
      confirmLabel: 'Create',
    );
    if (name != null) bloc.add(WatchlistCreated(name));
  }

  void _openStockPicker(BuildContext context, Watchlist watchlist) {
    context.pushNamed(
      RouteNames.addStock,
      pathParameters: {'watchlistId': watchlist.id},
    );
  }
}

/// One chip per watchlist; tapping a chip selects that watchlist.
class _WatchlistChips extends StatelessWidget {
  const _WatchlistChips({required this.watchlists, required this.selectedId});

  final List<Watchlist> watchlists;
  final String selectedId;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final watchlist in watchlists)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(watchlist.name),
                selected: watchlist.id == selectedId,
                onSelected: (_) => context.read<WatchlistBloc>().add(
                  WatchlistSelected(watchlist.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rename and delete for the selected watchlist.
class _WatchlistMenu extends StatelessWidget {
  const _WatchlistMenu({required this.watchlist});

  final Watchlist watchlist;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Watchlist options',
      onSelected: (action) {
        if (action == 'rename') _rename(context);
        if (action == 'delete') _delete(context);
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'rename', child: Text('Rename')),
        PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
    );
  }

  Future<void> _rename(BuildContext context) async {
    final bloc = context.read<WatchlistBloc>();
    final name = await showWatchlistNameDialog(
      context,
      title: 'Rename watchlist',
      confirmLabel: 'Save',
      initialName: watchlist.name,
    );
    if (name != null) {
      bloc.add(WatchlistRenamed(watchlistId: watchlist.id, name: name));
    }
  }

  Future<void> _delete(BuildContext context) async {
    final bloc = context.read<WatchlistBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${watchlist.name}"?'),
        content: const Text('Its stocks will be removed from this list.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.negative),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) bloc.add(WatchlistDeleted(watchlist.id));
  }
}

/// The selected watchlist's stocks: live prices, remove button and drag
/// handle. Rows are keyed by symbol, so after a reorder each row keeps its
/// own price subscription, and removing a row cancels its subscription.
class _StockList extends StatelessWidget {
  const _StockList({required this.watchlist});

  final Watchlist watchlist;

  @override
  Widget build(BuildContext context) {
    final marketRepository = sl<MarketRepository>();
    final stocksBySymbol = {
      for (final stock in marketRepository.stocks) stock.symbol: stock,
    };
    final stocks = <Stock>[
      for (final symbol in watchlist.symbols)
        if (stocksBySymbol[symbol] != null) stocksBySymbol[symbol]!,
    ];

    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: stocks.length,
      // onReorderItem already gives the final position: when an item moves
      // down, Flutter subtracts one for the item removed from above.
      onReorderItem: (fromIndex, toIndex) => context.read<WatchlistBloc>().add(
        WatchlistStockMoved(
          watchlistId: watchlist.id,
          fromIndex: fromIndex,
          toIndex: toIndex,
        ),
      ),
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
          actions: [
            IconButton(
              tooltip: 'Remove ${stock.symbol}',
              icon: const Icon(
                Icons.remove_circle_outline,
                color: AppColors.negative,
              ),
              onPressed: () => context.read<WatchlistBloc>().add(
                WatchlistStockRemoved(
                  watchlistId: watchlist.id,
                  symbol: stock.symbol,
                ),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.drag_handle, color: AppColors.textSecondary),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(
            message,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
