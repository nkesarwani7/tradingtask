import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/market/data/datasources/stock_catalog.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/portfolio/domain/entities/holding.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/entities/portfolio.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/trade_exception.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/place_order_usecase.dart';

import '../../../../helpers/test_data.dart';

// Unit test with two mocks: the portfolio repository (read and save) and the
// market repository (which stocks exist and their latest price).
void main() {
  late MockPortfolioRepository mockPortfolioRepository;
  late MockMarketRepository mockMarketRepository;
  late PlaceOrderUseCase placeOrderUseCase;

  final now = DateTime(2026, 12, 2, 11, 0);

  Quote tcsQuote(int pricePaise) =>
      Quote(symbol: 'TCS', pricePaise: pricePaise, previousClosePaise: 385575);

  /// The portfolio passed to the last savePortfolio call.
  Portfolio savedPortfolio() {
    return verify(() => mockPortfolioRepository.savePortfolio(captureAny()))
            .captured
            .single
        as Portfolio;
  }

  Matcher tradeException(String message) => throwsA(
    isA<TradeException>().having((e) => e.message, 'message', message),
  );

  setUpAll(() {
    registerFallbackValue(Portfolio.initial());
  });

  setUp(() {
    mockPortfolioRepository = MockPortfolioRepository();
    mockMarketRepository = MockMarketRepository();
    placeOrderUseCase = PlaceOrderUseCase(
      mockPortfolioRepository,
      mockMarketRepository,
      now: () => now,
    );

    when(() => mockMarketRepository.stocks).thenReturn(stockCatalog);
    when(() => mockMarketRepository.quoteOf('TCS'))
        .thenReturn(tcsQuote(385575));
    when(() => mockPortfolioRepository.portfolio)
        .thenReturn(Portfolio.initial());
    when(() => mockPortfolioRepository.savePortfolio(any()))
        .thenAnswer((_) async {});
  });

  group('successful orders', () {
    test('a buy is executed at the latest price, saved and returned', () async {
      // The price changes after the ticket showed ₹3,855.75.
      when(() => mockMarketRepository.quoteOf('TCS'))
          .thenReturn(tcsQuote(390000));

      final order = await placeOrderUseCase(
        symbol: 'TCS',
        side: OrderSide.buy,
        quantity: 2,
      );

      expect(order.pricePaise, 390000);
      expect(order.quantity, 2);
      expect(order.side, OrderSide.buy);
      expect(order.executedAt, now);
      expect(order.id, '${now.microsecondsSinceEpoch}');

      final saved = savedPortfolio();
      expect(saved.cashPaise, Portfolio.startingCashPaise - 2 * 390000);
      expect(
        saved.holdingOf('TCS'),
        Holding(symbol: 'TCS', quantity: 2, totalInvestedPaise: 780000),
      );
      expect(saved.orders, [order]);
    });

    test('a sell credits the cash and reduces the holding', () async {
      final owned = Portfolio(
        cashPaise: 1000,
        holdings: [
          Holding(symbol: 'TCS', quantity: 3, totalInvestedPaise: 1156725),
        ],
        orders: const [],
      );
      when(() => mockPortfolioRepository.portfolio).thenReturn(owned);

      final order = await placeOrderUseCase(
        symbol: 'TCS',
        side: OrderSide.sell,
        quantity: 1,
      );

      final saved = savedPortfolio();
      expect(saved.cashPaise, 1000 + 385575);
      expect(saved.holdingOf('TCS')!.quantity, 2);
      expect(saved.orders, [order]);
    });
  });

  group('rejected orders are never saved', () {
    test('an unknown stock is rejected before any price is read', () async {
      await expectLater(
        placeOrderUseCase(symbol: 'XYZ', side: OrderSide.buy, quantity: 1),
        tradeException('Unknown stock: XYZ'),
      );

      verifyNever(() => mockMarketRepository.quoteOf(any()));
      verifyNever(() => mockPortfolioRepository.savePortfolio(any()));
    });

    test('a buy with insufficient funds', () async {
      when(() => mockPortfolioRepository.portfolio).thenReturn(
        Portfolio(cashPaise: 385574, holdings: const [], orders: const []),
      );

      await expectLater(
        placeOrderUseCase(symbol: 'TCS', side: OrderSide.buy, quantity: 1),
        tradeException('Insufficient funds'),
      );

      verifyNever(() => mockPortfolioRepository.savePortfolio(any()));
    });

    test('a sell of more shares than owned', () async {
      when(() => mockPortfolioRepository.portfolio)
          .thenReturn(Portfolio.initial().execute(tTcsBuyOrder)); // owns 2

      await expectLater(
        placeOrderUseCase(symbol: 'TCS', side: OrderSide.sell, quantity: 3),
        tradeException('You own only 2 TCS shares'),
      );

      verifyNever(() => mockPortfolioRepository.savePortfolio(any()));
    });
  });

  group('one order at a time', () {
    test('a second order is rejected while the first is being saved', () async {
      final save = Completer<void>();
      when(() => mockPortfolioRepository.savePortfolio(any()))
          .thenAnswer((_) => save.future);

      final first = placeOrderUseCase(
        symbol: 'TCS',
        side: OrderSide.buy,
        quantity: 1,
      );

      await expectLater(
        placeOrderUseCase(symbol: 'TCS', side: OrderSide.buy, quantity: 1),
        tradeException('Another order is being placed'),
      );

      save.complete();
      await first;
      verify(() => mockPortfolioRepository.savePortfolio(any())).called(1);
    });
  });
}
