import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

/// Cartão de seção com título e ações opcionais.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.actions = const [], required this.child, this.flush = false});

  final String? title;
  final List<Widget> actions;
  final Widget child;

  /// Sem margem interna (tabelas e listas).
  final bool flush;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null || actions.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 12, 10),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              constraints: const BoxConstraints(minHeight: 50),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  if (title != null) Text(title!, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ),
            ),
          flush ? child : Padding(padding: const EdgeInsets.all(18), child: child),
        ],
      ),
    );
  }
}

class StatItem {
  const StatItem(this.label, this.value, {this.hint, this.hintColor});

  final String label;
  final String? value;
  final String? hint;
  final Color? hintColor;
}

/// Faixa de indicadores. O primeiro pode ser destacado em verde.
class StatsStrip extends StatelessWidget {
  const StatsStrip({super.key, required this.items, this.maxColumns = 4, this.highlightFirst = true});

  final List<StatItem> items;
  final int maxColumns;
  final bool highlightFirst;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final columns = width < 520 ? 2 : (width < 900 ? 3.clamp(1, maxColumns) : maxColumns).clamp(1, items.length);
      const gap = 12.0;
      final itemWidth = (width - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < items.length; i++)
            SizedBox(width: itemWidth, child: _StatTile(item: items[i], highlighted: highlightFirst && i == 0)),
        ],
      );
    });
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.item, required this.highlighted});

  final StatItem item;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final foreground = highlighted ? Colors.white : AppColors.text;
    final secondary = highlighted ? Colors.white.withOpacity(0.82) : AppColors.muted;
    return Container(
      constraints: const BoxConstraints(minHeight: 86),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: highlighted ? AppColors.heroGradient : null,
        color: highlighted ? null : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: highlighted ? null : Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.label, style: TextStyle(fontSize: 12, color: secondary), maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              item.value ?? '—',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w700, color: foreground, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          if (item.hint != null) ...[
            const SizedBox(height: 3),
            Text(item.hint!, style: TextStyle(fontSize: 11.5, color: item.hintColor ?? secondary)),
          ],
        ],
      ),
    );
  }
}

/// Lista de pares rótulo/valor.
class Facts extends StatelessWidget {
  const Facts({super.key, required this.items});

  final List<(String, Widget)> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: Text(items[i].$1, style: const TextStyle(color: AppColors.muted, fontSize: 13.5))),
                const SizedBox(width: 12),
                Flexible(
                  child: DefaultTextStyle.merge(
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, fontFeatures: [FontFeature.tabularFigures()]),
                    child: Align(alignment: Alignment.centerRight, child: items[i].$2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Texto de valor com "—" para vazio.
class ValueText extends StatelessWidget {
  const ValueText(this.value, {super.key, this.bold = false});

  final Object? value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final text = value?.toString();
    if (text == null || text.isEmpty) return const Text('—', style: TextStyle(color: AppColors.muted));
    return Text(text, style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null);
  }
}

const _statusColors = <String, Color>{
  'disponível': AppColors.success,
  'ativa': AppColors.success,
  'autorizado': AppColors.success,
  'sim': AppColors.success,
  'lançamento': AppColors.success,
  'accepted': AppColors.success,
  'pendente': AppColors.warning,
  'indefinido': AppColors.warning,
  'queued': AppColors.warning,
  'sending': AppColors.warning,
  'unknown': AppColors.warning,
  'expirado': AppColors.muted,
  'inativa': AppColors.muted,
  'não': AppColors.muted,
  'skipped': AppColors.muted,
  'sem autorização registrada': AppColors.muted,
  'estornado': AppColors.danger,
  'estorno': AppColors.danger,
  'cancelado': AppColors.danger,
  'descadastrado': AppColors.danger,
  'failed': AppColors.danger,
  'resgatado': AppColors.info,
  'resgate': AppColors.info,
};

/// Situação com marcador colorido.
class StatusText extends StatelessWidget {
  const StatusText(this.value, {super.key, this.label});

  final String? value;

  /// Texto exibido, quando diferente do valor usado para a cor.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final text = value;
    if (text == null || text.isEmpty) return const Text('—', style: TextStyle(color: AppColors.muted));
    final color = _statusColors[text.toLowerCase()] ?? AppColors.text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Flexible(child: Text(label ?? text, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600))),
      ],
    );
  }
}

/// Link interno no estilo de texto.
class TextLink extends StatelessWidget {
  const TextLink(this.label, {super.key, required this.to, this.push = true});

  final String label;
  final String to;
  final bool push;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => push ? context.push(to) : context.go(to),
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(label, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// Paginação de 50 registros, como a API.
class PaginationBar extends StatelessWidget {
  const PaginationBar({super.key, required this.offset, required this.more, required this.onChange, this.pageSize = 50});

  final int offset;
  final bool more;
  final ValueChanged<int> onChange;
  final int pageSize;

  @override
  Widget build(BuildContext context) {
    final previous = offset > 0 ? () => onChange((offset - pageSize).clamp(0, offset)) : null;
    final next = more ? () => onChange(offset + pageSize) : null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
      child: LayoutBuilder(builder: (context, constraints) {
        final narrow = constraints.maxWidth < 420;
        return Row(
          children: [
            Expanded(
              child: Text('Página ${offset ~/ pageSize + 1}',
                  overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
            if (narrow) ...[
              IconButton.outlined(tooltip: 'Página anterior', onPressed: previous, icon: const Icon(Icons.chevron_left)),
              const SizedBox(width: 8),
              IconButton.outlined(tooltip: 'Próxima página', onPressed: next, icon: const Icon(Icons.chevron_right)),
            ] else ...[
              OutlinedButton(onPressed: previous, child: const Text('Anterior')),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: next, child: const Text('Próxima')),
            ],
          ],
        );
      }),
    );
  }
}

/// Distribui os filhos em colunas responsivas (formulários de filtros).
class ResponsiveFields extends StatelessWidget {
  const ResponsiveFields({super.key, required this.children, this.minFieldWidth = 220, this.maxColumns = 4});

  final List<Widget> children;
  final double minFieldWidth;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 12.0;
      final columns = ((constraints.maxWidth + gap) / (minFieldWidth + gap)).floor().clamp(1, maxColumns);
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: [for (final child in children) SizedBox(width: width, child: child)],
      );
    });
  }
}
