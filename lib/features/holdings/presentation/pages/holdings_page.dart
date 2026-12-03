import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../di/injection.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../../../portfolio/domain/entities/holding.dart';
import '../../../portfolio/domain/usecases/sort_holdings_usecase.dart';
import '../bloc/holdings_bloc.dart';
import '../bloc/holdings_event.dart';
import '../bloc/holdings_state.dart';
import '../widgets/holding_list_tile.dart';
import '../widgets/holdings_summary.dart';

/// The stocks the user owns, with a portfolio summary and live values.
///
/// HoldingsBloc provides the holdings in the chosen sort order and re-sorts
/// them when prices move. Live prices never go through the bloc's state:
/// each row and the summary listen to the shared MarketRepository
/// themselves.
class HoldingsPage extends StatelessWidget {
  const HoldingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          sl<HoldingsBloc>()..add(const HoldingsSubscriptionRequested()),
      child: const _HoldingsView(),
    );
  }
}

class _HoldingsView extends StatelessWidget {
  const _HoldingsView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HoldingsBloc, HoldingsState>(
      builder: (context, state) {
        final hasHoldings =
            state.status == HoldingsStatus.success && state.holdings.isNotEmpty;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Holdings'),
            actions: [if (hasHoldings) _SortMenu(selected: state.sort)],
          ),
          body: switch (state.status) {
            HoldingsStatus.initial || HoldingsStatus.loading => const Center(
              child: CircularProgressIndicator(),
            ),
            HoldingsStatus.failure => _HoldingsMessage(
              icon: Icons.error_outline,
              message: state.errorMessage ?? 'Could not load holdings',
            ),
            HoldingsStatus.success when state.holdings.isEmpty =>
              const _HoldingsMessage(
                icon: Icons.account_balance_wallet_outlined,
                message: 'No holdings yet',
              ),
            HoldingsStatus.success => _HoldingsList(holdings: state.holdings),
          },
        );
      },
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.selected});

  final HoldingsSort selected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<HoldingsSort>(
      tooltip: 'Sort',
      icon: const Icon(Icons.sort),
      onSelected: (sort) =>
          context.read<HoldingsBloc>().add(HoldingsSortChanged(sort)),
      itemBuilder: (context) => [
        CheckedPopupMenuItem(
          value: HoldingsSort.profitLoss,
          checked: selected == HoldingsSort.profitLoss,
          child: const Text('Profit/loss'),
        ),
        CheckedPopupMenuItem(
          value: HoldingsSort.currentValue,
          checked: selected == HoldingsSort.currentValue,
          child: const Text('Current value'),
        ),
        CheckedPopupMenuItem(
          value: HoldingsSort.symbol,
          checked: selected == HoldingsSort.symbol,
          child: const Text('Symbol'),
        ),
      ],
    );
  }
}

/// The summary card, then one row per holding. Rows are keyed by symbol, so
/// each keeps its own price subscription when the order changes.
class _HoldingsList extends StatelessWidget {
  const _HoldingsList({required this.holdings});

  final List<Holding> holdings;

  @override
  Widget build(BuildContext context) {
    final marketRepository = sl<MarketRepository>();
    final namesBySymbol = {
      for (final stock in marketRepository.stocks) stock.symbol: stock.name,
    };

    return Column(
      children: [
        HoldingsSummary(holdings: holdings, marketRepository: marketRepository),
        Expanded(
          child: ListView.separated(
            itemCount: holdings.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final holding = holdings[index];
              return HoldingListTile(
                key: ValueKey(holding.symbol),
                holding: holding,
                name: namesBySymbol[holding.symbol] ?? holding.symbol,
                marketRepository: marketRepository,
                onTap: () => context.pushNamed(
                  RouteNames.stockDetail,
                  pathParameters: {'symbol': holding.symbol},
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HoldingsMessage extends StatelessWidget {
  const _HoldingsMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
