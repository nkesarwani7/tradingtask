import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../di/injection.dart';
import '../../features/holdings/presentation/pages/holdings_page.dart';
import '../../features/market/presentation/pages/market_page.dart';
import '../../features/market/presentation/pages/stock_detail_page.dart';
import '../../features/orders/presentation/pages/order_receipt_page.dart';
import '../../features/orders/presentation/pages/orders_page.dart';
import '../../features/portfolio/domain/entities/order.dart';
import '../../features/trade/presentation/pages/trade_ticket_page.dart';
import '../../features/watchlist/presentation/bloc/watchlist_bloc.dart';
import '../../features/watchlist/presentation/bloc/watchlist_event.dart';
import '../../features/watchlist/presentation/pages/add_stock_page.dart';
import '../../features/watchlist/presentation/pages/watchlist_page.dart';
import 'app_shell.dart';
import 'route_names.dart';
import 'route_paths.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: RoutePaths.market,
  routes: [
    // The four bottom-navigation tabs. indexedStack keeps every tab alive,
    // so each tab keeps its scroll position and state when switching tabs.
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RoutePaths.market,
              name: RouteNames.market,
              builder: (context, state) => const MarketPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            // One WatchlistBloc for the whole Watchlist tab. The watchlist
            // page and the stock picker are both inside this ShellRoute, so
            // they share the same bloc instance.
            ShellRoute(
              builder: (context, state, child) => BlocProvider(
                create: (_) =>
                    sl<WatchlistBloc>()
                      ..add(const WatchlistSubscriptionRequested()),
                child: child,
              ),
              routes: [
                GoRoute(
                  path: RoutePaths.watchlist,
                  name: RouteNames.watchlist,
                  builder: (context, state) => const WatchlistPage(),
                  routes: [
                    GoRoute(
                      path: RoutePaths.addStock,
                      name: RouteNames.addStock,
                      builder: (context, state) => AddStockPage(
                        watchlistId: state.pathParameters['watchlistId']!,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RoutePaths.holdings,
              name: RouteNames.holdings,
              builder: (context, state) => const HoldingsPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: RoutePaths.orders,
              name: RouteNames.orders,
              builder: (context, state) => const OrdersPage(),
            ),
          ],
        ),
      ],
    ),
    // Outside the shell, so it opens full screen above the tab bar.
    // Opened with pushNamed so Back returns to the tab it came from.
    GoRoute(
      path: RoutePaths.stockDetail,
      name: RouteNames.stockDetail,
      builder: (context, state) =>
          StockDetailPage(symbol: state.pathParameters['symbol']!),
    ),
    // Full screen, opened from Stock Detail with pushNamed. The side comes
    // from the query parameter; anything other than "sell" opens Buy.
    GoRoute(
      path: RoutePaths.tradeTicket,
      name: RouteNames.tradeTicket,
      builder: (context, state) => TradeTicketPage(
        symbol: state.pathParameters['symbol']!,
        initialSide: state.uri.queryParameters['side'] == OrderSide.sell.name
            ? OrderSide.sell
            : OrderSide.buy,
      ),
    ),
    // Also full screen. The trade ticket replaces itself with this page, so
    // Done (or Back) returns to the screen the ticket was opened from.
    GoRoute(
      path: RoutePaths.orderReceipt,
      name: RouteNames.orderReceipt,
      builder: (context, state) =>
          OrderReceiptPage(orderId: state.pathParameters['orderId']!),
    ),
  ],
);
