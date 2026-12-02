import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key, this.embedded = false});

  /// Dentro do layout autenticado (sem Scaffold próprio).
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('404', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: AppColors.primary)),
            const SizedBox(height: 8),
            const Text('Página não encontrada', style: TextStyle(fontSize: 16, color: AppColors.muted)),
            const SizedBox(height: 20),
            FilledButton(onPressed: () => context.go('/dashboard'), child: const Text('Voltar ao início')),
          ],
        ),
      ),
    );
    return embedded ? content : Scaffold(body: content);
  }
}
