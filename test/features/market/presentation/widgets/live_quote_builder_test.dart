import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingtask/core/money/money_format.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/presentation/widgets/live_quote_builder.dart';

import '../../../../helpers/test_data.dart';

void main() {
  late MarketRepositoryImpl marketRepository;
  late Map<String, int> buildCounts;

  setUp(() {
    marketRepository = MarketRepositoryImpl(
      stocks: threeStocks,
      random: FixedRandom(alwaysUp),
    );
    buildCounts = {};
  });

  Widget priceRow(String symbol) {
    return LiveQuoteBuilder(
      key: ValueKey(symbol),
      marketRepository: marketRepository,
      symbol: symbol,
      builder: (context, quote) {
        buildCounts[symbol] = (buildCounts[symbol] ?? 0) + 1;
        return Text('$symbol ${formatRupees(quote.pricePaise)}');
      },
    );
  }

  Widget screen(List<String> symbols) {
    return MaterialApp(
      home: Column(children: [for (final s in symbols) priceRow(s)]),
    );
  }

  testWidgets('a price update rebuilds only that stock', (tester) async {
    await tester.pumpWidget(screen(['AAA', 'BBB', 'CCC']));
    expect(buildCounts, {'AAA': 1, 'BBB': 1, 'CCC': 1});

    marketRepository.start();
    await runSlots(tester, marketRepository, 1); // AAA's slot
    marketRepository.pause();

    expect(find.text('AAA ₹100.10'), findsOneWidget);
    expect(buildCounts, {'AAA': 2, 'BBB': 1, 'CCC': 1});
  });
}
