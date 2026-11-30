import 'package:material_ui/material_ui.dart';

import '../features/market/domain/repositories/market_repository.dart';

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
    return MaterialApp(
      title: 'Trading App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      // Replaced by MaterialApp.router and the tab screens in Stage 2.
      home: const Scaffold(body: Center(child: Text('Trading App'))),
    );
  }
}
