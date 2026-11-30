import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'di/injection.dart';
import 'features/market/domain/repositories/market_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();

  final marketRepository = sl<MarketRepository>();
  marketRepository.start();
  runApp(TradingApp(marketRepository: marketRepository));
}
