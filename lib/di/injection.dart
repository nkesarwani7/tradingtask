import 'package:get_it/get_it.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import '../core/constants/storage_keys.dart';
import '../features/market/data/repositories/market_repository_impl.dart';
import '../features/market/domain/repositories/market_repository.dart';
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

  sl.registerLazySingleton<MarketRepository>(() => MarketRepositoryImpl());
  sl.registerLazySingleton<WatchlistRepository>(() => WatchlistRepositoryImpl(watchlistBox), dispose: (repository) => repository.dispose());

  // Use cases
  sl.registerLazySingleton<CreateWatchlistUseCase>(() => CreateWatchlistUseCase(sl<WatchlistRepository>()));
  sl.registerLazySingleton<RenameWatchlistUseCase>(() => RenameWatchlistUseCase(sl<WatchlistRepository>()));
  sl.registerLazySingleton<AddStockToWatchlistUseCase>(() => AddStockToWatchlistUseCase(sl<WatchlistRepository>(), sl<MarketRepository>()));

  // BLoCs are factories: the BlocProvider that creates one also closes it.
  sl.registerFactory<WatchlistBloc>(() => WatchlistBloc(sl<WatchlistRepository>(), sl<CreateWatchlistUseCase>(), sl<RenameWatchlistUseCase>(), sl<AddStockToWatchlistUseCase>()));
}
