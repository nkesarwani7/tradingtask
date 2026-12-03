import 'dart:async';

import '../../../market/domain/entities/quote.dart';
import '../../../market/domain/repositories/market_repository.dart';

/// Signals each time the price of any of the given stocks changes. Used by
/// the Holdings screen to re-sort when prices move; the prices themselves
/// are read again by SortHoldingsUseCase.
class WatchPriceChangesUseCase {
  final MarketRepository _marketRepository;

  WatchPriceChangesUseCase(this._marketRepository);

  /// Listens to each stock's quote stream while the returned stream is
  /// listened to, and stops listening to all of them when it is cancelled.
  Stream<void> call(List<String> symbols) {
    final subscriptions = <StreamSubscription<Quote>>[];
    late final StreamController<void> controller;
    controller = StreamController<void>(
      onListen: () {
        for (final symbol in symbols) {
          subscriptions.add(
            _marketRepository
                .watchQuote(symbol)
                .listen((_) => controller.add(null)),
          );
        }
      },
      onCancel: () => Future.wait(
        subscriptions.map((subscription) => subscription.cancel()),
      ),
    );
    return controller.stream;
  }
}
