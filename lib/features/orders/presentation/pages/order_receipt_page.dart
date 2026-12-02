import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';
import '../../../../di/injection.dart';
import '../../../portfolio/domain/entities/order.dart';
import '../bloc/order_receipt_bloc.dart';
import '../bloc/order_receipt_event.dart';
import '../bloc/order_receipt_state.dart';

/// Receipt for one executed order, e.g. /order/1764667800000000.
class OrderReceiptPage extends StatelessWidget {
  const OrderReceiptPage({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          sl<OrderReceiptBloc>()..add(OrderReceiptRequested(orderId)),
      child: _OrderReceiptView(orderId: orderId),
    );
  }
}

class _OrderReceiptView extends StatelessWidget {
  const _OrderReceiptView({required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrderReceiptBloc, OrderReceiptState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Order receipt')),
          body: switch (state.status) {
            OrderReceiptStatus.initial || OrderReceiptStatus.loading =>
              const Center(child: CircularProgressIndicator()),
            OrderReceiptStatus.success => _ReceiptDetails(order: state.order!),
            OrderReceiptStatus.notFound => _ReceiptMessage(
              icon: Icons.search_off,
              message: 'This order could not be found.',
            ),
            OrderReceiptStatus.failure => _ReceiptMessage(
              icon: Icons.error_outline,
              message:
                  state.errorMessage ??
                  'Something went wrong. Please try again.',
              onRetry: () => context.read<OrderReceiptBloc>().add(
                OrderReceiptRequested(orderId),
              ),
            ),
          },
        );
      },
    );
  }
}

/// Goes back to the screen the receipt was opened from: Stock Detail after a
/// trade, or the order list. If there is nothing to go back to (the receipt
/// was opened directly by its URL), opens the Orders tab instead.
void _close(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.goNamed(RouteNames.orders);
  }
}

class _ReceiptDetails extends StatelessWidget {
  const _ReceiptDetails({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final localizations = MaterialLocalizations.of(context);
    final executedAt =
        '${localizations.formatShortDate(order.executedAt)}, '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(order.executedAt))}';
    final (sideLabel, sideColor) = switch (order.side) {
      OrderSide.buy => ('Buy', AppColors.positive),
      OrderSide.sell => ('Sell', AppColors.negative),
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Icon(Icons.check_circle, size: 56, color: AppColors.positive),
        const SizedBox(height: 12),
        Text(
          'Order executed',
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: 24),
        _ReceiptRow(
          label: 'Order type',
          value: sideLabel,
          valueStyle: textTheme.titleMedium?.copyWith(color: sideColor),
        ),
        _ReceiptRow(label: 'Stock', value: order.symbol),
        _ReceiptRow(label: 'Quantity', value: '${order.quantity}'),
        _ReceiptRow(
          label: 'Price per share',
          value: formatRupees(order.pricePaise),
        ),
        _ReceiptRow(
          label: 'Total value',
          value: formatRupees(order.valuePaise),
          valueStyle: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        _ReceiptRow(label: 'Executed at', value: executedAt),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => _close(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            label,
            style: textTheme.bodyLarge?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          trailing: Text(value, style: valueStyle ?? textTheme.titleMedium),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _ReceiptMessage extends StatelessWidget {
  const _ReceiptMessage({
    required this.icon,
    required this.message,
    this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (onRetry != null) ...[
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
              const SizedBox(height: 8),
            ],
            TextButton(
              onPressed: () => _close(context),
              child: const Text('Back'),
            ),
          ],
        ),
      ),
    );
  }
}
