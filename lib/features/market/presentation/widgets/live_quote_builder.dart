import 'package:flutter/widgets.dart';

import '../../domain/entities/quote.dart';
import '../../domain/repositories/market_repository.dart';

/// Shows live data for one stock. Only the widgets returned by [builder] are
/// rebuilt when that stock's price changes.
///
/// Wrap just the price part of a row in this widget, so the rest of the row
/// is not rebuilt on every price update.
class LiveQuoteBuilder extends StatelessWidget {
  const LiveQuoteBuilder({
    super.key,
    required this.marketRepository,
    required this.symbol,
    required this.builder,
  });

  final MarketRepository marketRepository;
  final String symbol;
  final Widget Function(BuildContext context, Quote quote) builder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Quote>(
      // A different symbol gets a new StreamBuilder, so it starts from that
      // symbol's current quote instead of the previous symbol's last value.
      key: ValueKey(symbol),
      initialData: marketRepository.quoteOf(symbol),
      stream: marketRepository.watchQuote(symbol),
      builder: (context, snapshot) => builder(context, snapshot.data!),
    );
  }
}
