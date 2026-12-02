import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/splash_page.dart';
import '../../features/cashback/presentation/cashback_page.dart';
import '../../features/cashback/presentation/rules_page.dart';
import '../../features/clients/presentation/client_profile_page.dart';
import '../../features/clients/presentation/clients_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/marketing/presentation/audience_page.dart';
import '../../features/marketing/presentation/automations_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../widgets/app_shell.dart';
import 'not_found_page.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final _shellKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

/// Decide o destino conforme o estado da sessão. Exposto para testes.
String? authRedirect(AuthStatus status, Uri uri) {
  final path = uri.path;
  final atLogin = path == '/login';
  final atSplash = path == '/splash';
  final from = uri.queryParameters['from'];
  switch (status) {
    case AuthStatus.unknown:
      return atSplash ? null : '/splash?from=${Uri.encodeComponent(uri.toString())}';
    case AuthStatus.unauthenticated:
      if (atLogin) return null;
      final target = atSplash ? from : uri.toString();
      return target == null || target == '/' || target.startsWith('/login') || target.startsWith('/splash')
          ? '/login'
          : '/login?from=${Uri.encodeComponent(target)}';
    case AuthStatus.authenticated:
      if (atLogin || atSplash) {
        return from != null && from.startsWith('/') && !from.startsWith('/login') && !from.startsWith('/splash') ? from : '/dashboard';
      }
      return null;
  }
}

Page<void> _tab(GoRouterState state, Widget child) => NoTransitionPage(key: state.pageKey, child: child);

final routerProvider = Provider<GoRouter>((ref) {
  final status = ValueNotifier<AuthStatus>(ref.read(authControllerProvider).status);
  ref.listen(authControllerProvider, (_, next) => status.value = next.status);
  ref.onDispose(status.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/dashboard',
    refreshListenable: status,
    redirect: (context, state) => authRedirect(status.value, state.uri),
    errorBuilder: (context, state) => const NotFoundPage(),
    routes: [
      GoRoute(path: '/', redirect: (_, __) => '/dashboard'),
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      // Rotas antigas do frontend React.
      GoRoute(path: '/segmentation', redirect: (_, __) => '/sat-audience'),
      GoRoute(path: '/campaigns', redirect: (_, __) => '/sat-audience'),
      GoRoute(path: '/history', redirect: (_, __) => '/sat-audience'),
      GoRoute(path: '/automations', redirect: (_, __) => '/sat-audience/automations'),
      ShellRoute(
        navigatorKey: _shellKey,
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/dashboard', pageBuilder: (_, state) => _tab(state, const DashboardPage())),
          GoRoute(
            path: '/contacts',
            pageBuilder: (_, state) => _tab(state, const ClientsPage()),
            routes: [
              GoRoute(
                path: ':id',
                builder: (_, state) {
                  final id = int.tryParse(state.pathParameters['id'] ?? '');
                  return id == null ? const NotFoundPage(embedded: true) : ClientProfilePage(key: ValueKey(id), customerId: id);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/cashback',
            pageBuilder: (_, state) => _tab(
              state,
              CashbackPage(
                key: ValueKey(state.uri.query),
                customer: state.uri.queryParameters['customer'],
                saleDate: state.uri.queryParameters['date'],
                saleId: state.uri.queryParameters['sale'],
              ),
            ),
            routes: [GoRoute(path: 'rules', builder: (_, __) => const RulesPage())],
          ),
          GoRoute(
            path: '/sat-audience',
            pageBuilder: (_, state) => _tab(
              state,
              AudiencePage(key: ValueKey(state.uri.query), customer: state.uri.queryParameters['customer']),
            ),
            routes: [GoRoute(path: 'automations', builder: (_, __) => const AutomationsPage())],
          ),
          GoRoute(path: '/settings', pageBuilder: (_, state) => _tab(state, const SettingsPage())),
        ],
      ),
    ],
  );
});
