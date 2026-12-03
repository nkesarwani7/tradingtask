import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/core/constants/storage_keys.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/holdings/presentation/bloc/holdings_bloc.dart';
import 'package:tradingtask/features/market/data/datasources/stock_catalog.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/market/domain/entities/stock.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
import 'package:tradingtask/features/orders/presentation/bloc/order_receipt_bloc.dart';
import 'package:tradingtask/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:tradingtask/features/portfolio/data/repositories/portfolio_repository_impl.dart';
import 'package:tradingtask/features/portfolio/domain/entities/order.dart';
import 'package:tradingtask/features/portfolio/domain/entities/portfolio.dart';
import 'package:tradingtask/features/portfolio/domain/repositories/portfolio_repository.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/get_order_by_id_usecase.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/get_portfolio_usecase.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/place_order_usecase.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/sort_holdings_usecase.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/watch_holdings_usecase.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/watch_orders_usecase.dart';
import 'package:tradingtask/features/portfolio/domain/usecases/watch_price_changes_usecase.dart';
import 'package:tradingtask/features/trade/presentation/bloc/trade_ticket_bloc.dart';
import 'package:tradingtask/features/watchlist/data/repositories/watchlist_repository_impl.dart';
import 'package:tradingtask/features/watchlist/domain/entities/watchlist.dart';
import 'package:tradingtask/features/watchlist/domain/repositories/watchlist_repository.dart';
import 'package:tradingtask/features/watchlist/domain/usecases/add_stock_to_watchlist_usecase.dart';
import 'package:tradingtask/features/watchlist/domain/usecases/create_watchlist_usecase.dart';
import 'package:tradingtask/features/watchlist/domain/usecases/rename_watchlist_usecase.dart';
import 'package:tradingtask/features/watchlist/presentation/bloc/watchlist_bloc.dart';

// Mocks: fake versions of real classes. In each test you decide what they return.
class MockMarketRepository extends Mock implements MarketRepository {}

class MockWatchlistRepository extends Mock implements WatchlistRepository {}

class MockCreateWatchlistUseCase extends Mock
    implements CreateWatchlistUseCase {}

class MockRenameWatchlistUseCase extends Mock
    implements RenameWatchlistUseCase {}

class MockAddStockToWatchlistUseCase extends Mock
    implements AddStockToWatchlistUseCase {}

class MockPortfolioRepository extends Mock implements PortfolioRepository {}

class MockPlaceOrderUseCase extends Mock implements PlaceOrderUseCase {}

class MockGetPortfolioUseCase extends Mock implements GetPortfolioUseCase {}

class MockWatchOrdersUseCase extends Mock implements WatchOrdersUseCase {}

class MockGetOrderByIdUseCase extends Mock implements GetOrderByIdUseCase {}

class MockWatchHoldingsUseCase extends Mock implements WatchHoldingsUseCase {}

class MockSortHoldingsUseCase extends Mock implements SortHoldingsUseCase {}

class MockWatchPriceChangesUseCase extends Mock
    implements WatchPriceChangesUseCase {}

class MockBox extends Mock implements Box<dynamic> {}

/// Registers the real watchlist use cases and WatchlistBloc in sl, the same
/// way configureDependencies does. MarketRepository and WatchlistRepository
/// must already be registered.
void registerWatchlistDependencies() {
  sl.registerLazySingleton<CreateWatchlistUseCase>(
    () => CreateWatchlistUseCase(sl<WatchlistRepository>()),
  );
  sl.registerLazySingleton<RenameWatchlistUseCase>(
    () => RenameWatchlistUseCase(sl<WatchlistRepository>()),
  );
  sl.registerLazySingleton<AddStockToWatchlistUseCase>(
    () => AddStockToWatchlistUseCase(
      sl<WatchlistRepository>(),
      sl<MarketRepository>(),
    ),
  );
  sl.registerFactory<WatchlistBloc>(
    () => WatchlistBloc(
      sl<WatchlistRepository>(),
      sl<CreateWatchlistUseCase>(),
      sl<RenameWatchlistUseCase>(),
      sl<AddStockToWatchlistUseCase>(),
    ),
  );
}

/// Registers the real trading use cases and BLoCs in sl, the same way
/// configureDependencies does. MarketRepository and PortfolioRepository must
/// already be registered. PlaceOrderUseCase is a lazy singleton, as in the
/// app, so its one-order-at-a-time guard is shared.
void registerTradingDependencies() {
  sl.registerLazySingleton<PlaceOrderUseCase>(
    () => PlaceOrderUseCase(sl<PortfolioRepository>(), sl<MarketRepository>()),
  );
  sl.registerLazySingleton<GetPortfolioUseCase>(
    () => GetPortfolioUseCase(sl<PortfolioRepository>()),
  );
  sl.registerLazySingleton<WatchOrdersUseCase>(
    () => WatchOrdersUseCase(sl<PortfolioRepository>()),
  );
  sl.registerLazySingleton<GetOrderByIdUseCase>(
    () => GetOrderByIdUseCase(sl<PortfolioRepository>()),
  );
  sl.registerLazySingleton<WatchHoldingsUseCase>(
    () => WatchHoldingsUseCase(sl<PortfolioRepository>()),
  );
  sl.registerLazySingleton<SortHoldingsUseCase>(
    () => SortHoldingsUseCase(sl<MarketRepository>()),
  );
  sl.registerLazySingleton<WatchPriceChangesUseCase>(
    () => WatchPriceChangesUseCase(sl<MarketRepository>()),
  );
  sl.registerFactory<TradeTicketBloc>(
    () => TradeTicketBloc(sl<GetPortfolioUseCase>(), sl<PlaceOrderUseCase>()),
  );
  sl.registerFactory<OrderReceiptBloc>(
    () => OrderReceiptBloc(sl<GetOrderByIdUseCase>()),
  );
  sl.registerFactory<OrdersBloc>(() => OrdersBloc(sl<WatchOrdersUseCase>()));
  sl.registerFactory<HoldingsBloc>(
    () => HoldingsBloc(
      sl<WatchHoldingsUseCase>(),
      sl<SortHoldingsUseCase>(),
      sl<WatchPriceChangesUseCase>(),
    ),
  );
}

/// Stubs [market] with the ten catalog stocks, each priced at its previous
/// close, and gives every stock its own stream. Returns those stream
/// controllers, so a test can push a new quote for one stock or check
/// whether anything is still listening to it.
Map<String, StreamController<Quote>> stubLiveQuotes(
  MockMarketRepository market,
) {
  when(() => market.stocks).thenReturn(stockCatalog);
  final controllers = <String, StreamController<Quote>>{};
  for (final stock in stockCatalog) {
    final controller = StreamController<Quote>.broadcast();
    controllers[stock.symbol] = controller;
    when(() => market.quoteOf(stock.symbol)).thenReturn(
      Quote(
        symbol: stock.symbol,
        pricePaise: stock.previousClosePaise,
        previousClosePaise: stock.previousClosePaise,
      ),
    );
    when(() => market.watchQuote(stock.symbol))
        .thenAnswer((_) => controller.stream);
  }
  return controllers;
}

/// The real WatchlistRepositoryImpl on a mocked Hive box, for widget tests:
/// no disk access, but the real repository logic.
/// [stored] is what the box holds: null means first launch (default
/// watchlist), an empty list means every watchlist was deleted.
WatchlistRepositoryImpl inMemoryWatchlistRepository({List<Watchlist>? stored}) {
  final box = MockBox();
  when(() => box.get(StorageKeys.watchlistsKey)).thenReturn(
    stored == null
        ? null
        : [
            for (final watchlist in stored)
              {
                'id': watchlist.id,
                'name': watchlist.name,
                'symbols': watchlist.symbols,
              },
          ],
  );
  when(() => box.put(any<dynamic>(), any<dynamic>())).thenAnswer((_) async {});
  return WatchlistRepositoryImpl(box);
}

/// The real PortfolioRepositoryImpl on a mocked Hive box, for widget tests:
/// no disk access, but the real repository logic. [storedRecord] is what the
/// box holds: null means first launch (₹10,00,000, no orders); any other
/// value is read as the saved record, so a test can also pass corrupt data.
PortfolioRepositoryImpl inMemoryPortfolioRepository({Object? storedRecord}) {
  final box = MockBox();
  when(() => box.get(StorageKeys.portfolioKey)).thenReturn(storedRecord);
  when(() => box.put(any<dynamic>(), any<dynamic>())).thenAnswer((_) async {});
  return PortfolioRepositoryImpl(box);
}

// Fixtures: sample orders and a portfolio shared by the trading tests.
final tOrderTime = DateTime(2026, 12, 2, 10, 30);

final tTcsBuyOrder = Order(
  id: 'o1',
  symbol: 'TCS',
  side: OrderSide.buy,
  quantity: 2,
  pricePaise: 385575,
  executedAt: tOrderTime,
);

final tInfyBuyOrder = Order(
  id: 'o2',
  symbol: 'INFY',
  side: OrderSide.buy,
  quantity: 1,
  pricePaise: 155410,
  executedAt: tOrderTime.add(const Duration(minutes: 5)),
);

/// The initial portfolio after buying 2 TCS, then 1 INFY. Orders newest
/// first: [tInfyBuyOrder, tTcsBuyOrder].
final tPortfolioWithOrders = Portfolio.initial()
    .execute(tTcsBuyOrder)
    .execute(tInfyBuyOrder);

// Fixtures: sample watchlists shared by the watchlist tests.
final tTechWatchlist = Watchlist(
  id: 'tech',
  name: 'Tech',
  symbols: ['TCS', 'INFY'],
);

final tBanksWatchlist = Watchlist(
  id: 'banks',
  name: 'Banks',
  symbols: ['SBIN'],
);

const threeStocks = [
  Stock(symbol: 'AAA', name: 'Stock A', previousClosePaise: 10000),
  Stock(symbol: 'BBB', name: 'Stock B', previousClosePaise: 20000),
  Stock(symbol: 'CCC', name: 'Stock C', previousClosePaise: 30000),
];

/// The feed calls `nextInt(5)` once per slot and subtracts 2, so 4 moves
/// the price up by 2 steps (+₹0.10).
const alwaysUp = 4;

/// A Random that always returns the same value.
class FixedRandom implements Random {
  FixedRandom(this.value);

  final int value;

  @override
  int nextInt(int max) => value;

  @override
  double nextDouble() => throw UnimplementedError();

  @override
  bool nextBool() => throw UnimplementedError();
}

/// Advances fake time by exactly [slots] timer periods.
Future<void> runSlots(
  WidgetTester tester,
  MarketRepositoryImpl feed,
  int slots,
) {
  final slotMicroseconds = 1000000 ~/ feed.slotsPerSecond;
  return tester.pump(Duration(microseconds: slotMicroseconds * slots));
}

/// Listens to every stock's stream and collects all events in order.
List<Quote> recordAllQuotes(MarketRepositoryImpl feed) {
  final events = <Quote>[];
  for (final stock in feed.stocks) {
    feed.watchQuote(stock.symbol).listen(events.add);
  }
  return events;
}

int countFor(List<Quote> events, String symbol) =>
    events.where((quote) => quote.symbol == symbol).length;
