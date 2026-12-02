import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/portfolio_storage_exception.dart';
import 'package:tradingtask/features/portfolio/domain/exceptions/trade_exception.dart';
import 'package:tradingtask/features/trade/presentation/bloc/trade_ticket_bloc.dart';
import 'package:tradingtask/features/trade/presentation/bloc/trade_ticket_event.dart';
import 'package:tradingtask/features/trade/presentation/bloc/trade_ticket_state.dart';

import '../../../../helpers/test_data.dart';

// Bloc test: add events, then check the states the bloc emits. Both use
// cases are mocks, so no repository or market is involved.
void main() {
  late MockGetPortfolioUseCase mockGetPortfolioUseCase;
  late MockPlaceOrderUseCase mockPlaceOrderUseCase;

  // tPortfolioWithOrders: 2 TCS (o1) and 1 INFY (o2) bought from ₹10,00,000.
  final cashPaise = tPortfolioWithOrders.cashPaise;
  const started = TradeTicketStarted(symbol: 'TCS', side: OrderSide.buy);

  /// The state right after a successful start for TCS (2 shares owned).
  TradeTicketState ready({
    OrderSide side = OrderSide.buy,
    int? quantity,
    String? error,
  }) {
    return TradeTicketState(
      status: TradeTicketStatus.ready,
      symbol: 'TCS',
      side: side,
      quantity: quantity,
      cashPaise: cashPaise,
      ownedQuantity: 2,
      errorMessage: error,
    );
  }

  setUpAll(() {
    registerFallbackValue(OrderSide.buy);
  });

  setUp(() {
    mockGetPortfolioUseCase = MockGetPortfolioUseCase();
    mockPlaceOrderUseCase = MockPlaceOrderUseCase();
    when(() => mockGetPortfolioUseCase.call()).thenReturn(tPortfolioWithOrders);
  });

  TradeTicketBloc buildBloc() =>
      TradeTicketBloc(mockGetPortfolioUseCase, mockPlaceOrderUseCase);

  /// Stubs PlaceOrderUseCase to answer every call with [answer].
  void whenPlacingOrder(Future<Order> Function(Invocation) answer) {
    when(
      () => mockPlaceOrderUseCase.call(
        symbol: any(named: 'symbol'),
        side: any(named: 'side'),
        quantity: any(named: 'quantity'),
      ),
    ).thenAnswer(answer);
  }

  group('start', () {
    blocTest<TradeTicketBloc, TradeTicketState>(
      'reads the portfolio once and shows the cash and shares owned',
      build: buildBloc,
      act: (bloc) => bloc.add(started),
      expect: () => [ready()],
      verify: (_) {
        verify(() => mockGetPortfolioUseCase.call()).called(1);
      },
    );

    blocTest<TradeTicketBloc, TradeTicketState>(
      'an unreadable portfolio makes the ticket unavailable',
      setUp: () {
        when(() => mockGetPortfolioUseCase.call()).thenThrow(
          const PortfolioStorageException(
            'Your saved portfolio could not be read.',
          ),
        );
      },
      build: buildBloc,
      act: (bloc) => bloc.add(started),
      expect: () => [
        const TradeTicketState(
          status: TradeTicketStatus.unavailable,
          symbol: 'TCS',
          side: OrderSide.buy,
          errorMessage: 'Your saved portfolio could not be read.',
        ),
      ],
    );
  });

  group('editing', () {
    blocTest<TradeTicketBloc, TradeTicketState>(
      'switches between Buy and Sell',
      build: buildBloc,
      act: (bloc) => bloc
        ..add(started)
        ..add(const TradeSideChanged(OrderSide.sell))
        ..add(const TradeSideChanged(OrderSide.buy)),
      skip: 1,
      expect: () => [ready(side: OrderSide.sell), ready()],
    );

    blocTest<TradeTicketBloc, TradeTicketState>(
      'a whole number becomes the quantity; other text clears it',
      build: buildBloc,
      act: (bloc) => bloc
        ..add(started)
        ..add(const TradeQuantityChanged(' 12 '))
        ..add(const TradeQuantityChanged('abc')),
      skip: 1,
      expect: () => [ready(quantity: 12), ready()],
    );
  });

  group('submit', () {
    blocTest<TradeTicketBloc, TradeTicketState>(
      'a buy goes through PlaceOrderUseCase and ends in success',
      setUp: () => whenPlacingOrder((_) async => tTcsBuyOrder),
      build: buildBloc,
      act: (bloc) => bloc
        ..add(started)
        ..add(const TradeQuantityChanged('2'))
        ..add(const TradeOrderSubmitted()),
      skip: 2,
      expect: () => [
        ready(quantity: 2).copyWith(status: TradeTicketStatus.submitting),
        ready(quantity: 2).copyWith(
          status: TradeTicketStatus.success,
          executedOrder: tTcsBuyOrder,
        ),
      ],
      verify: (_) {
        verify(
          () => mockPlaceOrderUseCase.call(
            symbol: 'TCS',
            side: OrderSide.buy,
            quantity: 2,
          ),
        ).called(1);
      },
    );

    blocTest<TradeTicketBloc, TradeTicketState>(
      'a rejected order returns to ready with its message; input is kept',
      setUp: () => whenPlacingOrder(
        (_) async => throw const TradeException('Insufficient funds'),
      ),
      build: buildBloc,
      act: (bloc) => bloc
        ..add(started)
        ..add(const TradeQuantityChanged('9999'))
        ..add(const TradeOrderSubmitted()),
      skip: 2,
      expect: () => [
        ready(quantity: 9999).copyWith(status: TradeTicketStatus.submitting),
        ready(quantity: 9999, error: 'Insufficient funds'),
      ],
    );

    blocTest<TradeTicketBloc, TradeTicketState>(
      'an invalid quantity is reported without calling PlaceOrderUseCase',
      build: buildBloc,
      act: (bloc) => bloc
        ..add(started)
        ..add(const TradeQuantityChanged('abc'))
        ..add(const TradeOrderSubmitted()),
      skip: 1, // the cleared quantity equals the started state
      expect: () => [ready(error: 'Enter a quantity')],
      verify: (_) {
        verifyNever(
          () => mockPlaceOrderUseCase.call(
            symbol: any(named: 'symbol'),
            side: any(named: 'side'),
            quantity: any(named: 'quantity'),
          ),
        );
      },
    );
  });

  group('validationMessageAt', () {
    // TCS at ₹3,855.75; 2 TCS owned.
    const price = 385575;

    TradeTicketState ticket({
      OrderSide side = OrderSide.buy,
      int? quantity,
      int cash = 1000000,
      int owned = 2,
    }) {
      return TradeTicketState(
        status: TradeTicketStatus.ready,
        symbol: 'TCS',
        side: side,
        quantity: quantity,
        cashPaise: cash,
        ownedQuantity: owned,
      );
    }

    test('the quantity must be entered and from 1 to the maximum', () {
      expect(ticket().validationMessageAt(price), 'Enter a quantity');
      expect(
        ticket(quantity: 0).validationMessageAt(price),
        'Quantity must be at least 1',
      );
      expect(
        ticket(quantity: Order.maxQuantity + 1).validationMessageAt(price),
        'Quantity is too large',
      );
    });

    test('a buy needs enough cash at the live price', () {
      final state = ticket(quantity: 2, cash: 2 * price);

      expect(state.validationMessageAt(price), isNull);
      expect(state.validationMessageAt(price + 5), 'Insufficient funds');
    });

    test('a sell needs enough shares', () {
      expect(
        ticket(side: OrderSide.sell, quantity: 3).validationMessageAt(price),
        'You own only 2 TCS shares',
      );
      expect(
        ticket(
          side: OrderSide.sell,
          quantity: 1,
          owned: 0,
        ).validationMessageAt(price),
        'You do not own any TCS shares',
      );
    });
  });
}
