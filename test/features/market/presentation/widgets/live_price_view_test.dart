import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/core/constants/app_colors.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/market/presentation/widgets/live_price_view.dart';

import '../../../../helpers/test_data.dart';

// Widget test with a mocked MarketRepository, so each test decides exactly
// which quote is shown and when a new one arrives.
void main() {
  late MockMarketRepository mockMarketRepository;
  late StreamController<Quote> quoteController;

  Quote quote(int pricePaise) =>
      Quote(symbol: 'AAA', pricePaise: pricePaise, previousClosePaise: 10000);

  setUp(() {
    mockMarketRepository = MockMarketRepository();
    quoteController = StreamController<Quote>.broadcast();
    when(() => mockMarketRepository.watchQuote('AAA'))
        .thenAnswer((_) => quoteController.stream);
  });

  tearDown(() => quoteController.close());

  Future<void> pumpView(WidgetTester tester, int pricePaise) async {
    when(() => mockMarketRepository.quoteOf('AAA'))
        .thenReturn(quote(pricePaise));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LivePriceView(
            marketRepository: mockMarketRepository,
            symbol: 'AAA',
          ),
        ),
      ),
    );
  }

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  testWidgets('a rise shows price, change and percent in positive colour', (
    tester,
  ) async {
    await pumpView(tester, 10125);

    expect(find.text('₹101.25'), findsOneWidget);
    expect(colorOf(tester, '+₹1.25 (+1.25%)'), AppColors.positive);
  });

  testWidgets('a fall is shown in negative colour', (tester) async {
    await pumpView(tester, 9950);

    expect(find.text('₹99.50'), findsOneWidget);
    expect(colorOf(tester, '-₹0.50 (-0.50%)'), AppColors.negative);
  });

  testWidgets('no change is shown in the secondary text colour', (
    tester,
  ) async {
    await pumpView(tester, 10000);

    expect(colorOf(tester, '₹0.00 (0.00%)'), AppColors.textSecondary);
  });

  testWidgets('updates when a new quote arrives', (tester) async {
    await pumpView(tester, 10000);

    quoteController.add(quote(10050));
    await tester.pump();

    expect(find.text('₹100.50'), findsOneWidget);
    expect(find.text('+₹0.50 (+0.50%)'), findsOneWidget);
  });
}
