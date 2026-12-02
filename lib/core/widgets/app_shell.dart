import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/access/sat_access.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../theme/app_theme.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.path);

  final String label;
  final IconData icon;
  final String path;
}

const navItems = [
  NavItem('Dashboard', Icons.space_dashboard_outlined, '/dashboard'),
  NavItem('Clientes', Icons.people_alt_outlined, '/contacts'),
  NavItem('Cashback', Icons.account_balance_wallet_outlined, '/cashback'),
  NavItem('Marketing', Icons.campaign_outlined, '/sat-audience'),
  NavItem('Configurações', Icons.settings_outlined, '/settings'),
];

const desktopBreakpoint = 900.0;

int navIndexFor(String location) {
  final index = navItems.indexWhere((item) => location == item.path || location.startsWith('${item.path}/'));
  return index < 0 ? 0 : index;
}

/// Estrutura das telas autenticadas: menu lateral no desktop, barra inferior no celular.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final selected = navIndexFor(location);
    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth >= desktopBreakpoint) {
        return Scaffold(
          body: Row(
            children: [
              _Sidebar(selected: selected, compact: constraints.maxWidth < 1100),
              Expanded(child: child),
            ],
          ),
        );
      }
      return Scaffold(
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selected,
          height: 66,
          onDestinationSelected: (index) => context.go(navItems[index].path),
          destinations: [
            for (final item in navItems) NavigationDestination(icon: Icon(item.icon), label: item.label),
          ],
        ),
      );
    });
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.selected, required this.compact});

  final int selected;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(authControllerProvider.select((state) => state.user?.email));
    return Container(
      width: compact ? 76 : 248,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.sidebar, Color(0xFF0F4532)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 64,
              child: Row(
                mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  if (!compact) const SizedBox(width: 18),
                  const BrandMark(size: 34),
                  if (!compact) ...[
                    const SizedBox(width: 10),
                    const Flexible(child: BrandName(color: Colors.white)),
                    const SizedBox(width: 12),
                  ],
                ],
              ),
            ),
            Divider(color: Colors.white.withOpacity(0.1)),
            const SizedBox(height: 10),
            for (var i = 0; i < navItems.length; i++) _SidebarItem(item: navItems[i], active: i == selected, compact: compact),
            const Spacer(),
            Divider(color: Colors.white.withOpacity(0.1)),
            if (!compact && email != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 16, 2),
                child: Text(email, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
              ),
            _SidebarButton(
              icon: Icons.logout,
              label: 'Sair',
              compact: compact,
              onTap: () => ref.read(authControllerProvider.notifier).logout(),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.item, required this.active, required this.compact});

  final NavItem item;
  final bool active;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Tooltip(
        message: compact ? item.label : '',
        child: Material(
          color: active ? Colors.white.withOpacity(0.13) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => context.go(item.path),
            child: Semantics(
              selected: active,
              button: true,
              label: item.label,
              child: Container(
                height: 44,
                padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: active ? const Border(left: BorderSide(color: AppColors.sidebarAccent, width: 3)) : null,
                ),
                child: Row(
                  mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                  children: [
                    Icon(item.icon, size: 20, color: active ? Colors.white : Colors.white.withOpacity(0.75)),
                    if (!compact) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: active ? Colors.white : Colors.white.withOpacity(0.82),
                            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarButton extends StatelessWidget {
  const _SidebarButton({required this.icon, required this.label, required this.compact, required this.onTap});

  final IconData icon;
  final String label;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              if (!compact) const SizedBox(width: 14),
              Icon(icon, size: 20, color: Colors.white.withOpacity(0.75)),
              if (!compact) ...[
                const SizedBox(width: 12),
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.82)))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF34D399), Color(0xFF0F9F6E)]),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(Icons.savings_outlined, color: Colors.white, size: size * 0.58),
    );
  }
}

class BrandName extends StatelessWidget {
  const BrandName({super.key, this.color = AppColors.text, this.size = 17});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      TextSpan(children: [
        TextSpan(
            text: 'SAT ',
            style: TextStyle(fontWeight: FontWeight.w800, color: color == Colors.white ? AppColors.sidebarAccent : AppColors.primary)),
        const TextSpan(text: 'Cashback', style: TextStyle(fontWeight: FontWeight.w300)),
      ]),
      style: TextStyle(color: color, fontSize: size, letterSpacing: -0.2),
    );
  }
}

/// Cabeçalho + conteúdo rolável de cada tela.
class PageScaffold extends StatelessWidget {
  const PageScaffold({super.key, required this.title, this.subtitle, this.actions = const [], required this.children});

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final padding = wide ? 24.0 : 14.0;
    return Column(
      children: [
        Material(
          color: Colors.white,
          child: Container(
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
            padding: EdgeInsets.fromLTRB(wide ? 24 : 8, 0, wide ? 16 : 8, 0),
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 64,
                child: Row(
                  children: [
                    if (GoRouter.maybeOf(context)?.canPop() ?? false)
                      IconButton(tooltip: 'Voltar', icon: const Icon(Icons.arrow_back), onPressed: () => context.pop())
                    else if (!wide) ...[
                      const SizedBox(width: 6),
                      const BrandMark(size: 30),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                          if (subtitle != null)
                            Text(subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    if (wide) ...[
                      for (final action in actions) Padding(padding: const EdgeInsets.only(left: 8), child: action),
                      const SizedBox(width: 12),
                    ],
                    const UserMenu(),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(padding),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!wide && actions.isNotEmpty) ...[
                        Wrap(spacing: 8, runSpacing: 8, children: actions),
                        const SizedBox(height: 14),
                      ],
                      for (var i = 0; i < children.length; i++) ...[
                        if (i > 0) const SizedBox(height: 20),
                        children[i],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Usuário conectado, função no SAT e saída.
class UserMenu extends ConsumerWidget {
  const UserMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(authControllerProvider.select((state) => state.user?.email)) ?? '';
    final access = ref.watch(satAccessProvider).valueOrNull;
    return PopupMenuButton<String>(
      tooltip: 'Conta',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == 'settings') context.go('/settings');
        if (value == 'logout') ref.read(authControllerProvider.notifier).logout();
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(email, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
              if (access != null)
                Text('${access.roleLabel} · ${access.branchesLabel}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
            value: 'settings', child: ListTile(dense: true, leading: Icon(Icons.settings_outlined), title: Text('Configurações'))),
        const PopupMenuItem(value: 'logout', child: ListTile(dense: true, leading: Icon(Icons.logout), title: Text('Sair'))),
      ],
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: CircleAvatar(
          radius: 17,
          backgroundColor: AppColors.primary.withOpacity(0.12),
          child: Text(
            email.isEmpty ? '?' : email[0].toUpperCase(),
            style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

/// Aviso exibido quando a função do usuário não permite a tela.
class PermissionNotice extends StatelessWidget {
  const PermissionNotice(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Row(
            children: [
              const Icon(Icons.lock_outline, color: AppColors.muted),
              const SizedBox(width: 12),
              Expanded(child: Text(message, style: const TextStyle(color: AppColors.muted))),
            ],
          ),
        ),
      );
}
