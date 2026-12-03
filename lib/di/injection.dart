import 'package:get_it/get_it.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import '../core/constants/storage_keys.dart';
import '../features/holdings/presentation/bloc/holdings_bloc.dart';
import '../features/market/data/repositories/market_repository_impl.dart';
import '../features/market/domain/repositories/market_repository.dart';
import '../features/orders/presentation/bloc/order_receipt_bloc.dart';
import '../features/orders/presentation/bloc/orders_bloc.dart';
import '../features/portfolio/data/repositories/portfolio_repository_impl.dart';
import '../features/portfolio/domain/repositories/portfolio_repository.dart';
import '../features/portfolio/domain/usecases/get_order_by_id_usecase.dart';
import '../features/portfolio/domain/usecases/get_portfolio_usecase.dart';
import '../features/portfolio/domain/usecases/place_order_usecase.dart';
import '../features/portfolio/domain/usecases/sort_holdings_usecase.dart';
import '../features/portfolio/domain/usecases/watch_holdings_usecase.dart';
import '../features/portfolio/domain/usecases/watch_orders_usecase.dart';
import '../features/portfolio/domain/usecases/watch_price_changes_usecase.dart';
import '../features/trade/presentation/bloc/trade_ticket_bloc.dart';
import '../features/watchlist/data/repositories/watchlist_repository_impl.dart';
import '../features/watchlist/domain/repositories/watchlist_repository.dart';
import '../features/watchlist/domain/usecases/add_stock_to_watchlist_usecase.dart';
import '../features/watchlist/domain/usecases/create_watchlist_usecase.dart';
import '../features/watchlist/domain/usecases/rename_watchlist_usecase.dart';
import '../features/watchlist/presentation/bloc/watchlist_bloc.dart';

final sl = GetIt.instance;

Future<void> configureDependencies() async {
  // Local storage. Each repository receives its own opened box.
  await Hive.initFlutter();
  final watchlistBox = await Hive.openBox(StorageKeys.watchlistsBox);
  final portfolioBox = await Hive.openBox(StorageKeys.portfolioBox);

  sl.registerLazySingleton<MarketRepository>(() => MarketRepositoryImpl());
  sl.registerLazySingleton<WatchlistRepository>(() => WatchlistRepositoryImpl(watchlistBox), dispose: (repository) => repository.dispose());
  sl.registerLazySingleton<PortfolioRepository>(() => PortfolioRepositoryImpl(portfolioBox), dispose: (repository) => repository.dispose());

  // Use cases
  sl.registerLazySingleton<CreateWatchlistUseCase>(() => CreateWatchlistUseCase(sl<WatchlistRepository>()));
  sl.registerLazySingleton<RenameWatchlistUseCase>(() => RenameWatchlistUseCase(sl<WatchlistRepository>()));
  sl.registerLazySingleton<AddStockToWatchlistUseCase>(() => AddStockToWatchlistUseCase(sl<WatchlistRepository>(), sl<MarketRepository>()));
  // A lazy singleton on purpose: its one-order-at-a-time guard must be shared by every trade ticket.
  sl.registerLazySingleton<PlaceOrderUseCase>(() => PlaceOrderUseCase(sl<PortfolioRepository>(), sl<MarketRepository>()));
  sl.registerLazySingleton<GetPortfolioUseCase>(() => GetPortfolioUseCase(sl<PortfolioRepository>()));
  sl.registerLazySingleton<WatchOrdersUseCase>(() => WatchOrdersUseCase(sl<PortfolioRepository>()));
  sl.registerLazySingleton<GetOrderByIdUseCase>(() => GetOrderByIdUseCase(sl<PortfolioRepository>()));
  sl.registerLazySingleton<WatchHoldingsUseCase>(() => WatchHoldingsUseCase(sl<PortfolioRepository>()));
  sl.registerLazySingleton<SortHoldingsUseCase>(() => SortHoldingsUseCase(sl<MarketRepository>()));
  sl.registerLazySingleton<WatchPriceChangesUseCase>(() => WatchPriceChangesUseCase(sl<MarketRepository>()));

  // BLoCs are factories: the BlocProvider that creates one also closes it.
  sl.registerFactory<WatchlistBloc>(() => WatchlistBloc(sl<WatchlistRepository>(), sl<CreateWatchlistUseCase>(), sl<RenameWatchlistUseCase>(), sl<AddStockToWatchlistUseCase>()));
  sl.registerFactory<TradeTicketBloc>(() => TradeTicketBloc(sl<GetPortfolioUseCase>(), sl<PlaceOrderUseCase>()));
  sl.registerFactory<OrderReceiptBloc>(() => OrderReceiptBloc(sl<GetOrderByIdUseCase>()));
  sl.registerFactory<OrdersBloc>(() => OrdersBloc(sl<WatchOrdersUseCase>()));
  sl.registerFactory<HoldingsBloc>(() => HoldingsBloc(sl<WatchHoldingsUseCase>(), sl<SortHoldingsUseCase>(), sl<WatchPriceChangesUseCase>()));
}
