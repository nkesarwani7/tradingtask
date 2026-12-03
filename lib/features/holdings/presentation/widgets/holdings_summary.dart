import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';
import '../../../market/domain/entities/quote.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../../../portfolio/domain/entities/holding.dart';
import 'profit_loss_text.dart';

/// Totals for all holdings: what they cost, what they are worth now, and the
/// overall profit or loss. Cash is not included.
///
/// Listens to the price stream of every held stock and rebuilds only itself
/// when one of them changes. The totals are always calculated from the
/// latest prices in MarketRepository.
class HoldingsSummary extends StatefulWidget {
  const HoldingsSummary({
    super.key,
    required this.holdings,
    required this.marketRepository,
  });

  final List<Holding> holdings;
  final MarketRepository marketRepository;

  @override
  State<HoldingsSummary> createState() => _HoldingsSummaryState();
}

class _HoldingsSummaryState extends State<HoldingsSummary> {
  List<StreamSubscription<Quote>> _subscriptions = [];

  @override
  void initState() {
    super.initState();
    _listenToPrices();
  }

  @override
  void didUpdateWidget(HoldingsSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new list (after a trade or a new sort): listen to its stocks instead.
    if (oldWidget.holdings != widget.holdings) {
      _stopListening();
      _listenToPrices();
    }
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  void _listenToPrices() {
    _subscriptions = [
      for (final holding in widget.holdings)
        widget.marketRepository
            .watchQuote(holding.symbol)
            .listen((_) => setState(() {})),
    ];
  }

  void _stopListening() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    var investedPaise = 0;
    var currentValuePaise = 0;
    for (final holding in widget.holdings) {
      final pricePaise = widget.marketRepository
          .quoteOf(holding.symbol)
          .pricePaise;
      investedPaise += holding.totalInvestedPaise;
      currentValuePaise += holding.currentValuePaise(pricePaise);
    }
    final profitLossPaise = currentValuePaise - investedPaise;
    // Same formula as Holding.profitLossBasisPoints, for the whole portfolio.
    final basisPoints = investedPaise == 0
        ? 0
        : profitLossPaise * 10000 ~/ investedPaise;

    final valueStyle = Theme.of(context).textTheme.titleMedium;
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _SummaryRow(
              label: 'Invested',
              value: Text(formatRupees(investedPaise), style: valueStyle),
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'Current value',
              value: Text(formatRupees(currentValuePaise), style: valueStyle),
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'Total P&L',
              value: ProfitLossText(
                profitLossPaise: profitLossPaise,
                basisPoints: basisPoints,
                style: valueStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: AppColors.textSecondary),
        ),
        const Spacer(),
        value,
      ],
    );
  }
}
