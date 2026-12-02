import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tradingtask/app/app.dart';
import 'package:tradingtask/di/injection.dart';
import 'package:tradingtask/features/market/data/repositories/market_repository_impl.dart';
import 'package:tradingtask/features/market/domain/repositories/market_repository.dart';

/// Sends lifecycle states one step at a time, as the platform does on a real
/// device. AppLifecycleListener expects each intermediate state.
void changeLifecycle(WidgetTester tester, List<AppLifecycleState> states) {
  for (final state in states) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  // The app's pages call sl<MarketRepository>(), so each test registers one.
  tearDown(() => sl.reset());

  testWidgets('pauses the market in the background and resumes it on return', (
    tester,
  ) async {
    final marketRepository = MarketRepositoryImpl()..start();
    sl.registerSingleton<MarketRepository>(marketRepository);
    await tester.pumpWidget(TradingApp(marketRepository: marketRepository));
    changeLifecycle(tester, [AppLifecycleState.resumed]);
    expect(marketRepository.isRunning, isTrue);

    // App goes to the background.
    changeLifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    expect(marketRepository.isRunning, isFalse);

    // User comes back to the app.
    changeLifecycle(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(marketRepository.isRunning, isTrue);

    // testWidgets fails if a timer is still running when the test ends.
    marketRepository.pause();
  });
}
