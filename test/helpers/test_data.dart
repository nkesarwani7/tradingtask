import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tradingtask/core/constants/storage_keys.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/data/datasources/stock_catalog.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/entities/quote.dart';
import 'package:tradingtask/features/market/domain/entities/stock.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';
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

/// The feed calls `nextInt(5)` once per slot and subtracts 2, so:
const alwaysUp = 4; // +2 steps (+₹0.10)
const alwaysUnchanged = 2; // 0 steps
const alwaysDown = 0; // -2 steps (-₹0.10)

/// A Random that always returns the same value and counts its calls.
/// Because the feed asks once per slot, [calls] equals the slots run.
class FixedRandom implements Random {
  FixedRandom(this.value);

  final int value;
  int calls = 0;

  @override
  int nextInt(int max) {
    calls++;
    return value;
  }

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

/// Keeps the event loop busy so no timer can fire.
void blockEventLoop(Duration duration) {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsed < duration) {}
}
