import 'dart:async';

import 'package:hive_ce/hive_ce.dart';

import '../../../../core/constants/storage_keys.dart';
import '../../domain/entities/holding.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/portfolio.dart';
import '../../domain/exceptions/portfolio_storage_exception.dart';
import '../../domain/repositories/portfolio_repository.dart';

/// Stores the whole portfolio as ONE Hive record, so cash, holdings and
/// orders are always written together in a single `put`:
///
///     {
///       'cashPaise': 99969995,
///       'holdings': [
///         {'symbol': 'TCS', 'quantity': 3, 'totalInvestedPaise': 30005},
///       ],
///       'orders': [ // newest first
///         {'id': '...', 'symbol': 'TCS', 'side': 'buy', 'quantity': 3,
///          'pricePaise': 10005, 'executedAtMicros': 1764667800000000},
///       ],
///     }
///
/// Hive stores ints as doubles, which are exact up to 2^53 (about
/// ₹90 lakh crore in paise), far beyond any value this app can produce.
///
/// Saving writes first and only then changes and emits the portfolio, so a
/// failed write changes nothing. Loading is strict, because this is money:
/// an unreadable record is never repaired or overwritten.
class PortfolioRepositoryImpl implements PortfolioRepository {
  PortfolioRepositoryImpl(this._box) {
    _load();
  }

  static const loadFailedMessage = 'Your saved portfolio could not be read.';
  static const saveFailedMessage = 'Your portfolio could not be saved.';

  final Box<dynamic> _box;
  final _changes = StreamController<Portfolio>.broadcast();

  /// The latest saved portfolio. Null only when loading failed.
  Portfolio? _portfolio;

  /// Set when the stored record could not be read. Never cleared: the app
  /// must not trade on top of data it could not read.
  PortfolioStorageException? _loadError;

  @override
  Portfolio get portfolio {
    final loadError = _loadError;
    if (loadError != null) throw loadError;
    return _portfolio!;
  }

  @override
  Stream<Portfolio> watchPortfolio() {
    // Stream.multi gives each subscriber its own stream. The current value
    // is sent and the change listener attached in the same synchronous step,
    // so no change can be missed in between.
    return Stream.multi((subscriber) {
      final loadError = _loadError;
      if (loadError != null) {
        subscriber.addError(loadError);
        subscriber.close();
        return;
      }
      subscriber.add(_portfolio!);
      final subscription = _changes.stream.listen(
        subscriber.add,
        onDone: subscriber.close,
      );
      subscriber.onCancel = subscription.cancel;
    });
  }

  @override
  Future<void> savePortfolio(Portfolio portfolio) async {
    final loadError = _loadError;
    if (loadError != null) throw loadError;

    try {
      await _box.put(StorageKeys.portfolioKey, _toRecord(portfolio));
    } catch (_) {
      throw const PortfolioStorageException(saveFailedMessage);
    }
    _portfolio = portfolio;
    if (!_changes.isClosed) _changes.add(portfolio);
  }

  @override
  Future<void> dispose() => _changes.close();

  /// No record: a new user, starting with Portfolio.initial(). It is kept in
  /// memory only and saved with the first order. Nothing is written here.
  void _load() {
    try {
      final record = _box.get(StorageKeys.portfolioKey);
      _portfolio = record == null ? Portfolio.initial() : _fromRecord(record);
    } catch (_) {
      // A Hive read error, a field with the wrong type or a missing field
      // (a failed cast), or a value the entities reject.
      _loadError = const PortfolioStorageException(loadFailedMessage);
    }
  }

  Map<String, Object> _toRecord(Portfolio portfolio) {
    return {
      'cashPaise': portfolio.cashPaise,
      'holdings': [
        for (final holding in portfolio.holdings)
          {
            'symbol': holding.symbol,
            'quantity': holding.quantity,
            'totalInvestedPaise': holding.totalInvestedPaise,
          },
      ],
      'orders': [
        for (final order in portfolio.orders)
          {
            'id': order.id,
            'symbol': order.symbol,
            'side': order.side.name,
            'quantity': order.quantity,
            'pricePaise': order.pricePaise,
            'executedAtMicros': order.executedAt.microsecondsSinceEpoch,
          },
      ],
    };
  }

  Portfolio _fromRecord(Object record) {
    final map = record as Map;
    return Portfolio(
      cashPaise: map['cashPaise'] as int,
      holdings: [
        for (final item in map['holdings'] as List) _holdingFrom(item as Map),
      ],
      orders: [
        for (final item in map['orders'] as List) _orderFrom(item as Map),
      ],
    );
  }

  Holding _holdingFrom(Map map) {
    return Holding(
      symbol: map['symbol'] as String,
      quantity: map['quantity'] as int,
      totalInvestedPaise: map['totalInvestedPaise'] as int,
    );
  }

  Order _orderFrom(Map map) {
    return Order(
      id: map['id'] as String,
      symbol: map['symbol'] as String,
      side: OrderSide.values.byName(map['side'] as String),
      quantity: map['quantity'] as int,
      pricePaise: map['pricePaise'] as int,
      executedAt: DateTime.fromMicrosecondsSinceEpoch(
        map['executedAtMicros'] as int,
      ),
    );
  }
}
