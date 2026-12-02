import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../portfolio/domain/exceptions/portfolio_storage_exception.dart';
import '../../../portfolio/domain/exceptions/trade_exception.dart';
import '../../../portfolio/domain/usecases/get_portfolio_usecase.dart';
import '../../../portfolio/domain/usecases/place_order_usecase.dart';
import 'trade_ticket_event.dart';
import 'trade_ticket_state.dart';

/// The Buy/Sell ticket for one stock. The portfolio is read once on open;
/// live prices stay in the page, and PlaceOrderUseCase re-checks on submit.
class TradeTicketBloc extends Bloc<TradeTicketEvent, TradeTicketState> {
  final GetPortfolioUseCase _getPortfolioUseCase;
  final PlaceOrderUseCase _placeOrderUseCase;

  TradeTicketBloc(this._getPortfolioUseCase, this._placeOrderUseCase)
    : super(const TradeTicketState()) {
    on<TradeTicketStarted>(_onStarted);
    on<TradeSideChanged>(_onSideChanged);
    on<TradeQuantityChanged>(_onQuantityChanged);
    on<TradeOrderSubmitted>(_onOrderSubmitted);
  }

  void _onStarted(TradeTicketStarted event, Emitter<TradeTicketState> emit) {
    try {
      final portfolio = _getPortfolioUseCase.call();
      emit(
        TradeTicketState(
          status: TradeTicketStatus.ready,
          symbol: event.symbol,
          side: event.side,
          cashPaise: portfolio.cashPaise,
          ownedQuantity: portfolio.quantityOf(event.symbol),
        ),
      );
    } catch (error) {
      emit(
        TradeTicketState(
          status: TradeTicketStatus.unavailable,
          symbol: event.symbol,
          side: event.side,
          errorMessage: _messageFor(error),
        ),
      );
    }
  }

  void _onSideChanged(TradeSideChanged event, Emitter<TradeTicketState> emit) {
    if (state.status != TradeTicketStatus.ready) return;
    emit(state.copyWith(side: event.side, clearErrorMessage: true));
  }

  void _onQuantityChanged(
    TradeQuantityChanged event,
    Emitter<TradeTicketState> emit,
  ) {
    if (state.status != TradeTicketStatus.ready) return;
    // Empty text, "abc" or "1.5" give null: no usable quantity.
    final quantity = int.tryParse(event.text.trim());
    emit(
      state.copyWith(
        quantity: quantity,
        clearQuantity: quantity == null,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onOrderSubmitted(
    TradeOrderSubmitted event,
    Emitter<TradeTicketState> emit,
  ) async {
    // Ignored while an order is already being placed, after success, and
    // when trading is unavailable.
    if (state.status != TradeTicketStatus.ready) return;

    // The previous error is cleared first, so the same error happening twice
    // is still reported twice.
    emit(state.copyWith(clearErrorMessage: true));

    final quantityMessage = state.quantityMessage;
    if (quantityMessage != null) {
      emit(state.copyWith(errorMessage: quantityMessage));
      return;
    }

    emit(state.copyWith(status: TradeTicketStatus.submitting));
    try {
      final order = await _placeOrderUseCase.call(
        symbol: state.symbol,
        side: state.side,
        quantity: state.quantity!,
      );
      emit(
        state.copyWith(status: TradeTicketStatus.success, executedOrder: order),
      );
    } catch (error) {
      // Back to ready with the same side and quantity, so the user can fix
      // the order and try again.
      emit(
        state.copyWith(
          status: TradeTicketStatus.ready,
          errorMessage: _messageFor(error),
        ),
      );
    }
  }

  String _messageFor(Object error) {
    if (error is TradeException) return error.message;
    if (error is PortfolioStorageException) return error.message;
    return 'Something went wrong. Please try again.';
  }
}
