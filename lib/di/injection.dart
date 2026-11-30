import 'package:get_it/get_it.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import '../features/market/data/repositories/market_repository_impl.dart';
import '../features/market/domain/repositories/market_repository.dart';

final sl = GetIt.instance;

Future<void> configureDependencies() async {
  // Local storage. Each repository will open its own box here when the
  // watchlist and portfolio features are added.
  await Hive.initFlutter();

  sl.registerLazySingleton<MarketRepository>(() => MarketRepositoryImpl());
}
