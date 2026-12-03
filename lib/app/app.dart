import 'package:material_ui/material_ui.dart';

import '../core/constants/app_colors.dart';
import '../features/market/domain/repositories/market_repository.dart';
import 'router/app_router.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({super.key, required this.marketRepository});

  final MarketRepository marketRepository;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    // Stop price updates while the app is in the background and start them
    // again when the user comes back.
    _lifecycleListener = AppLifecycleListener(
      onPause: widget.marketRepository.pause,
      onResume: widget.marketRepository.start,
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Trading App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          surface: AppColors.surface,
          onSurface: AppColors.textPrimary,
          onSurfaceVariant: AppColors.textSecondary,
          outlineVariant: AppColors.divider,
          error: AppColors.negative,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surface,
          scrolledUnderElevation: 0,
        ),
        dividerTheme: const DividerThemeData(color: AppColors.divider),
      ),
      routerConfig: appRouter,
    );
  }
}
