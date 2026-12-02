import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import '../theme/app_theme.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.label = 'Carregando…', this.padding = const EdgeInsets.all(20)});

  final String label;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ],
        ),
      );
}

enum BannerTone { error, success, info }

/// Faixa de mensagem com borda lateral (erro, sucesso ou aviso).
class MessageBanner extends StatelessWidget {
  const MessageBanner(this.message, {super.key, this.tone = BannerTone.error, this.onRetry});

  final String message;
  final BannerTone tone;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final (color, background, icon) = switch (tone) {
      BannerTone.error => (AppColors.danger, const Color(0xFFFEF2F2), Icons.error_outline),
      BannerTone.success => (AppColors.success, const Color(0xFFECFDF5), Icons.check_circle_outline),
      BannerTone.info => (AppColors.info, const Color(0xFFF0F9FF), Icons.info_outline),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(10),
          border: Border(left: BorderSide(color: color, width: 4)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: TextStyle(color: color, fontSize: 13.5))),
            if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Tentar novamente')),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Text(message, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
      );
}

/// Exibe carregamento, erro (com nova tentativa) ou o conteúdo de um [AsyncValue].
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({super.key, required this.value, required this.data, this.onRetry, this.padding = EdgeInsets.zero});

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    // Mantém os dados anteriores visíveis durante a recarga.
    if (value.hasValue && !value.hasError) return data(value.requireValue);
    if (value.hasError) {
      return Padding(padding: padding, child: MessageBanner(errorMessage(value.error!), onRetry: onRetry));
    }
    return Padding(padding: padding, child: const LoadingView(padding: EdgeInsets.symmetric(vertical: 8)));
  }
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.danger : AppColors.primaryDark,
    ));
}

Future<bool> confirmAction(BuildContext context, {required String title, required String message, String confirm = 'Confirmar'}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(confirm)),
      ],
    ),
  );
  return result ?? false;
}
