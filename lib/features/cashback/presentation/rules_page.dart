import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive_table.dart';
import '../../access/sat_access.dart';
import '../data/cashback_repository.dart';

/// Regras de cashback por loja (tabela LOJAS do ERP), somente leitura.
class RulesPage extends ConsumerWidget {
  const RulesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(satAccessProvider);
    return PageScaffold(
      title: 'Regras de cashback',
      subtitle: 'Configuração por loja no ERP SAT',
      children: [
        AsyncValueView<SatAccess>(
          value: access,
          onRetry: () => ref.invalidate(satAccessProvider),
          data: (scope) {
            if (!scope.isAdmin) return const PermissionNotice('As regras de cashback são visíveis apenas para administradores.');
            final rules = ref.watch(cashbackRulesProvider);
            return SectionCard(
              title: 'Configuração por loja no ERP SAT',
              flush: true,
              child: AsyncValueView<List<Json>>(
                value: rules,
                padding: const EdgeInsets.all(16),
                onRetry: () => ref.invalidate(cashbackRulesProvider),
                data: (rows) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ResponsiveTable<Json>(
                      rows: rows,
                      columns: [
                        TableColumnDef('Loja', (r) => Text('Loja ${r['branch']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            title: true),
                        TableColumnDef('Nome', (r) => ValueText(r['name'])),
                        TableColumnDef('Cashback', (r) => StatusText(r['enabled'] == true ? 'Ativa' : 'Inativa')),
                        TableColumnDef('Percentual', (r) => Text(percentPoints(r['percent'])), numeric: true),
                        TableColumnDef('Percentual da venda', (r) => Text(percentPoints(r['sale_percent'])), numeric: true),
                        TableColumnDef('Compra mínima', (r) => Text(cents(r['minimum_cents'])), numeric: true),
                        TableColumnDef('Validade (dias)', (r) => ValueText(r['validity_days']), numeric: true),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
                      child: const Text(
                        'As regras são lidas da tabela LOJAS do ERP. Para alterá-las, use o cadastro de lojas no SAT.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
