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

  testWidgets('shows price and change, coloured by rise, fall or no change', (
    tester,
  ) async {
    await pumpView(tester, 10125);
    expect(find.text('₹101.25'), findsOneWidget);
    expect(colorOf(tester, '+₹1.25 (+1.25%)'), AppColors.positive);

    await tester.pumpWidget(const SizedBox()); // fresh view for each quote
    await pumpView(tester, 9950);
    expect(colorOf(tester, '-₹0.50 (-0.50%)'), AppColors.negative);

    await tester.pumpWidget(const SizedBox());
    await pumpView(tester, 10000);
    expect(colorOf(tester, '₹0.00 (0.00%)'), AppColors.textSecondary);
  });
}
