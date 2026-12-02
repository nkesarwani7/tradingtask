import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/money/money_format.dart';
import '../../../../di/injection.dart';
import '../../../portfolio/domain/entities/order.dart';
import '../bloc/orders_bloc.dart';
import '../bloc/orders_event.dart';
import '../bloc/orders_state.dart';

/// The order history, newest first. Tapping an order opens its receipt.
///
/// The Orders tab stays alive while other tabs are shown, so an order placed
/// elsewhere appears here straight away.
class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<OrdersBloc>()..add(const OrdersSubscriptionRequested()),
      child: const _OrdersView(),
    );
  }
}

class _OrdersView extends StatelessWidget {
  const _OrdersView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<OrdersBloc, OrdersState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(title: const Text('Orders')),
          body: switch (state.status) {
            OrdersStatus.initial || OrdersStatus.loading => const Center(
              child: CircularProgressIndicator(),
            ),
            OrdersStatus.failure => _OrdersMessage(
              icon: Icons.error_outline,
              message: state.errorMessage ?? 'Could not load orders',
            ),
            OrdersStatus.success when state.orders.isEmpty =>
              const _OrdersMessage(
                icon: Icons.receipt_long_outlined,
                message: 'No orders yet',
              ),
            OrdersStatus.success => ListView.separated(
              itemCount: state.orders.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final order = state.orders[index];
                return _OrderTile(key: ValueKey(order.id), order: order);
              },
            ),
          },
        );
      },
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final localizations = MaterialLocalizations.of(context);
    final executedAt =
        '${localizations.formatShortDate(order.executedAt)}, '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(order.executedAt))}';
    final (sideLabel, sideColor) = switch (order.side) {
      OrderSide.buy => ('BUY', AppColors.positive),
      OrderSide.sell => ('SELL', AppColors.negative),
    };

    return ListTile(
      onTap: () => context.pushNamed(
        RouteNames.orderReceipt,
        pathParameters: {'orderId': order.id},
      ),
      title: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$sideLabel  ',
              style: TextStyle(color: sideColor, fontWeight: FontWeight.w600),
            ),
            TextSpan(
              text: order.symbol,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
      subtitle: Text(
        '${order.quantity} × ${formatRupees(order.pricePaise)}\n$executedAt',
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      isThreeLine: true,
      trailing: Text(
        formatRupees(order.valuePaise),
        style: textTheme.titleMedium,
      ),
    );
  }
}

class _OrdersMessage extends StatelessWidget {
  const _OrdersMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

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
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
