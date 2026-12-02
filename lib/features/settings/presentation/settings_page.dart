import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../access/sat_access.dart';
import '../../auth/presentation/auth_controller.dart';

/// Conta, escopo SAT e situação das integrações.
///
/// A tela de configurações do frontend React exibia campos fixos da Evolution API
/// sem ligação com o backend. Aqui são mostrados apenas dados reais; a edição de
/// integrações e de empresas/filiais/usuários continua pendente de endpoints.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(authControllerProvider.select((state) => state.user?.email));
    final access = ref.watch(satAccessProvider);
    final scope = access.valueOrNull;

    final account = SectionCard(
      title: 'Conta e permissões',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Facts(items: [('Usuário', ValueText(email))]),
          const Divider(height: 1),
          AsyncValueView<SatAccess>(
            value: access,
            padding: const EdgeInsets.only(top: 12),
            onRetry: () => ref.invalidate(satAccessProvider),
            data: (scope) => Facts(items: [
              ('Função no SAT', Text(scope.roleLabel)),
              ('Filiais autorizadas', Text(scope.branchesLabel)),
              (
                'Lançamento e resgate no ERP',
                StatusText(scope.erpWrite ? 'Ativa' : 'Inativa', label: scope.erpWrite ? 'Habilitado' : 'Desabilitado')
              ),
            ]),
          ),
          const SizedBox(height: 12),
          const Text(
            'Funções e filiais são atribuídas pelo administrador no Supabase (app_metadata.sat).',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        ],
      ),
    );

    final cashback = SectionCard(
      title: 'Cashback e automações',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LinkTile(
            icon: Icons.rule,
            title: 'Regras de cashback por loja',
            subtitle: 'Percentual, compra mínima e validade, lidos da tabela LOJAS do ERP.',
            enabled: scope?.isAdmin ?? false,
            disabledHint: 'Disponível para administradores.',
            onTap: () => context.go('/cashback/rules'),
          ),
          const Divider(height: 1),
          _LinkTile(
            icon: Icons.auto_mode,
            title: 'Automações de WhatsApp',
            subtitle: 'Mensagens por geração, vencimento, inatividade e aniversário.',
            enabled: scope?.isNetworkAdmin ?? false,
            disabledHint: 'Disponível para administradores da rede.',
            onTap: () => context.go('/sat-audience/automations'),
          ),
        ],
      ),
    );

    final integrations = SectionCard(
      title: 'Integrações',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Facts(items: [
            ('API SAT Cashback', SelectableText(Env.satApiUrl)),
            ('ERP SAT (Firebird)', const Text('Configurado no backend')),
            ('WhatsApp (Evolution API)', const Text('Configurado no backend')),
          ]),
          const SizedBox(height: 12),
          const MessageBanner(
            'As credenciais do ERP e da Evolution API ficam apenas nas variáveis de ambiente do backend. '
            'Edição pela interface, dados da empresa, filiais e gestão de usuários ainda não têm endpoints e estão pendentes.',
            tone: BannerTone.info,
          ),
        ],
      ),
    );

    return PageScaffold(
      title: 'Configurações',
      subtitle: 'Conta, permissões e integrações',
      children: [
        LayoutBuilder(builder: (context, constraints) {
          if (constraints.maxWidth < 980) {
            return Column(children: [account, const SizedBox(height: 20), cashback, const SizedBox(height: 20), integrations]);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: account),
              const SizedBox(width: 20),
              Expanded(child: Column(children: [cashback, const SizedBox(height: 20), integrations])),
            ],
          );
        }),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sair'),
          ),
        ),
      ],
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.enabled,
    required this.disabledHint,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final String disabledHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        enabled: enabled,
        leading: Icon(icon, color: enabled ? AppColors.primary : AppColors.muted),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(enabled ? subtitle : '$subtitle $disabledHint'),
        trailing: enabled ? const Icon(Icons.chevron_right) : null,
        onTap: enabled ? onTap : null,
      );
}
