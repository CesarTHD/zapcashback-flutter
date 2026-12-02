import 'package:flutter/material.dart';

import '../../../core/widgets/app_shell.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(size: 52),
              SizedBox(height: 18),
              SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
            ],
          ),
        ),
      );
}
