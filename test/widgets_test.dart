import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sat_cashback/core/theme/app_theme.dart';
import 'package:sat_cashback/core/widgets/app_shell.dart';
import 'package:sat_cashback/core/widgets/blocks.dart';
import 'package:sat_cashback/core/widgets/responsive_table.dart';
import 'package:sat_cashback/features/auth/data/session_storage.dart';
import 'package:sat_cashback/features/auth/presentation/auth_controller.dart';
import 'package:sat_cashback/features/auth/presentation/login_page.dart';

Widget _app(Widget child, {Size size = const Size(1280, 900)}) => ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
      child: MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(theme: AppTheme.light(), home: Scaffold(body: child)),
      ),
    );

void main() {
  testWidgets('login valida campos obrigatórios', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
      child: MaterialApp(theme: AppTheme.light(), home: const LoginPage()),
    ));
    await tester.pump();

    expect(find.text('Bem-vindo(a) de volta'), findsOneWidget);
    expect(find.text('Lembrar de mim'), findsOneWidget);
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Informe o usuário'), findsOneWidget);
    expect(find.text('Informe a senha'), findsOneWidget);
  });

  testWidgets('tabela vira cartões em telas estreitas', (tester) async {
    final columns = [
      TableColumnDef<Map<String, String>>('Nome', (r) => Text(r['nome']!), title: true),
      TableColumnDef<Map<String, String>>('Cidade', (r) => Text(r['cidade']!)),
    ];
    final rows = [
      {'nome': 'Ana', 'cidade': 'Niterói'},
      {'nome': 'Bruno', 'cidade': 'Rio'},
    ];

    await tester.pumpWidget(_app(SizedBox(width: 1000, child: ResponsiveTable(columns: columns, rows: rows))));
    expect(find.byType(DataTable), findsOneWidget);

    await tester.pumpWidget(_app(SizedBox(width: 380, child: ResponsiveTable(columns: columns, rows: rows))));
    expect(find.byType(DataTable), findsNothing);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Cidade'), findsNWidgets(2));

    await tester.pumpWidget(_app(ResponsiveTable(columns: columns, rows: const <Map<String, String>>[])));
    expect(find.text('Nenhum registro encontrado.'), findsOneWidget);
  });

  testWidgets('indicadores e status renderizam valores vazios como travessão', (tester) async {
    await tester.pumpWidget(_app(const Column(children: [
      StatsStrip(items: [StatItem('Vendas', null), StatItem('Ticket', 'R\$ 10,00')]),
      StatusText('disponível'),
      StatusText(null),
    ])));
    expect(find.text('—'), findsNWidgets(2));
    expect(find.text('disponível'), findsOneWidget);
  });

  testWidgets('navegação ativa conforme a rota', (tester) async {
    expect(navIndexFor('/contacts/12'), 1);
    expect(navIndexFor('/cashback/rules'), 2);
    expect(navIndexFor('/sat-audience/automations'), 3);
    expect(navIndexFor('/desconhecida'), 0);
  });

  test('estado inicial de autenticação é desconhecido até restaurar a sessão', () {
    final container = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())]);
    addTearDown(container.dispose);
    expect(container.read(authControllerProvider).status, AuthStatus.unknown);
  });
}
