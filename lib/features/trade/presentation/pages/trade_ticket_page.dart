import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';
import '../../../../di/injection.dart';
import '../../../market/domain/entities/stock.dart';
import '../../../market/domain/repositories/market_repository.dart';
import '../../../market/presentation/widgets/live_price_view.dart';
import '../../../market/presentation/widgets/live_quote_builder.dart';
import '../../../portfolio/domain/entities/order.dart';
import '../bloc/trade_ticket_bloc.dart';
import '../bloc/trade_ticket_event.dart';
import '../bloc/trade_ticket_state.dart';

/// The Buy/Sell ticket for one stock, e.g. /stock/TCS/trade?side=buy.
///
/// Live prices never go through TradeTicketBloc: the price, the order value
/// and the submit button are built inside LiveQuoteBuilder, which listens to
/// the shared MarketRepository. Only that part rebuilds on a price change.
class TradeTicketPage extends StatelessWidget {
  const TradeTicketPage({
    super.key,
    required this.symbol,
    required this.initialSide,
  });

  final String symbol;
  final OrderSide initialSide;

  @override
  Widget build(BuildContext context) {
    final marketRepository = sl<MarketRepository>();
    final stock = _findStock(marketRepository.stocks);

    if (stock == null) {
      return Scaffold(
        appBar: AppBar(title: Text(symbol)),
        body: const Center(child: Text('Stock not found')),
      );
    }

    return BlocProvider(
      create: (_) =>
          sl<TradeTicketBloc>()
            ..add(TradeTicketStarted(symbol: stock.symbol, side: initialSide)),
      child: _TradeTicketView(stock: stock, marketRepository: marketRepository),
    );
  }

  Stock? _findStock(List<Stock> stocks) {
    for (final stock in stocks) {
      if (stock.symbol == symbol) return stock;
    }
    return null;
  }
}

class _TradeTicketView extends StatelessWidget {
  const _TradeTicketView({required this.stock, required this.marketRepository});

  final Stock stock;
  final MarketRepository marketRepository;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TradeTicketBloc, TradeTicketState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          current.status == TradeTicketStatus.success,
      listener: (context, state) {
        // Replace the ticket, so Back from the receipt returns to the screen
        // the ticket was opened from, not to a finished ticket.
        context.pushReplacementNamed(
          RouteNames.orderReceipt,
          pathParameters: {'orderId': state.executedOrder!.id},
        );
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: Text(stock.symbol)),
          body: switch (state.status) {
            TradeTicketStatus.initial => const Center(
              child: CircularProgressIndicator(),
            ),
            TradeTicketStatus.unavailable => _UnavailableMessage(
              message: state.errorMessage ?? 'Trading is not available.',
            ),
            _ => _TicketForm(
              stock: stock,
              marketRepository: marketRepository,
              state: state,
            ),
          },
        );
      },
    );
  }
}

class _TicketForm extends StatelessWidget {
  const _TicketForm({
    required this.stock,
    required this.marketRepository,
    required this.state,
  });

  final Stock stock;
  final MarketRepository marketRepository;
  final TradeTicketState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<TradeTicketBloc>();
    final textTheme = Theme.of(context).textTheme;
    final isEditable = state.status == TradeTicketStatus.ready;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          stock.name,
          style: textTheme.titleMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        LivePriceView(
          marketRepository: marketRepository,
          symbol: stock.symbol,
          large: true,
        ),
        const SizedBox(height: 24),
        SegmentedButton<OrderSide>(
          segments: const [
            ButtonSegment(value: OrderSide.buy, label: Text('Buy')),
            ButtonSegment(value: OrderSide.sell, label: Text('Sell')),
          ],
          selected: {state.side},
          onSelectionChanged: isEditable
              ? (selection) => bloc.add(TradeSideChanged(selection.single))
              : null,
        ),
        const SizedBox(height: 16),
        TextField(
          enabled: isEditable,
          keyboardType: TextInputType.number,
          // Whole numbers only, at most as many digits as Order.maxQuantity.
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(
              Order.maxQuantity.toString().length,
            ),
          ],
          decoration: const InputDecoration(
            labelText: 'Quantity',
            border: OutlineInputBorder(),
          ),
          onChanged: (text) => bloc.add(TradeQuantityChanged(text)),
        ),
        const SizedBox(height: 8),
        switch (state.side) {
          OrderSide.buy => _TicketRow(
            label: 'Available cash',
            value: formatRupees(state.cashPaise),
          ),
          OrderSide.sell => _TicketRow(
            label: 'Shares owned',
            value: '${state.ownedQuantity}',
          ),
        },
        // Everything that depends on the live price.
        LiveQuoteBuilder(
          marketRepository: marketRepository,
          symbol: stock.symbol,
          builder: (context, quote) => _PricedPart(
            state: state,
            pricePaise: quote.pricePaise,
            onSubmit: () => bloc.add(const TradeOrderSubmitted()),
          ),
        ),
      ],
    );
  }
}

class _PricedPart extends StatelessWidget {
  const _PricedPart({
    required this.state,
    required this.pricePaise,
    required this.onSubmit,
  });

  final TradeTicketState state;
  final int pricePaise;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final quantity = state.quantity;
    final validationMessage = state.validationMessageAt(pricePaise);
    final isSubmitting = state.status == TradeTicketStatus.submitting;
    final canSubmit =
        state.status == TradeTicketStatus.ready && validationMessage == null;
    final errorStyle = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: AppColors.negative);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TicketRow(
          label: 'Order value',
          value: quantity == null ? '—' : formatRupees(quantity * pricePaise),
        ),
        const SizedBox(height: 8),
        // While the field is empty there is nothing to correct yet, so the
        // "Enter a quantity" hint is not shown; the button is still disabled.
        if (validationMessage != null && quantity != null)
          Text(validationMessage, style: errorStyle),
        if (state.errorMessage != null)
          Text(state.errorMessage!, style: errorStyle),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: canSubmit ? onSubmit : null,
          child: isSubmitting
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit Order'),
        ),
      ],
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: textTheme.bodyLarge?.copyWith(color: AppColors.textSecondary),
      ),
      trailing: Text(value, style: textTheme.titleMedium),
    );
  }
}

class _UnavailableMessage extends StatelessWidget {
  const _UnavailableMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}
