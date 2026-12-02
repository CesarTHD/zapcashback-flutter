import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sat_cashback/core/format/formatters.dart';
import 'package:sat_cashback/core/network/api_client.dart';
import 'package:sat_cashback/core/theme/app_theme.dart';
import 'package:sat_cashback/core/widgets/app_shell.dart';
import 'package:sat_cashback/features/auth/data/session_storage.dart';
import 'package:sat_cashback/features/auth/presentation/auth_controller.dart';
import 'package:sat_cashback/features/cashback/presentation/cashback_page.dart';
import 'package:sat_cashback/features/cashback/presentation/rules_page.dart';
import 'package:sat_cashback/features/clients/presentation/client_profile_page.dart';
import 'package:sat_cashback/features/clients/presentation/clients_page.dart';
import 'package:sat_cashback/features/dashboard/presentation/dashboard_page.dart';
import 'package:sat_cashback/features/marketing/presentation/audience_page.dart';
import 'package:sat_cashback/features/marketing/presentation/automations_page.dart';
import 'package:sat_cashback/features/settings/presentation/settings_page.dart';

/// Respostas no formato devolvido pelo backend SAT (amostras sintéticas).
class _FakeApi extends SatApi {
  _FakeApi() : super(Dio());

  static final _client = {
    'CODCLI': 7,
    'NOME': 'MARIA APARECIDA DOS SANTOS OLIVEIRA',
    'CPF': '123.456.789-00',
    'CIDADE': 'NITEROI',
    'TELEFONE': '(21) 99999-0000',
    'NASCIMENTO': '1988-11-03',
    'COMPRAS': 12,
    'TOTAL_GASTO': '1534.20',
    'ULTIMA_COMPRA': '2026-11-20',
    'DIAS_SEM_COMPRAR': 8,
    'AVAILABLE': '1250',
    'WHATSAPP': 'Autorizado',
  };

  @override
  Future<Json> get(String path, {Map<String, Object?>? query}) async {
    if (path == '/access') return {'role': 'admin', 'branches': null, 'erpWrite': true};
    if (path == '/dashboard') {
      return {
        'daily': [
          for (var d = 1; d <= 28; d++)
            {'DIA': '2026-11-${d.toString().padLeft(2, '0')}', 'SEMANA': d % 7, 'VENDAS': d, 'TOTAL': '${d * 812.5}', 'CASHBACK_GERADO': '${d * 4}', 'CASHBACK_RESGATADO': '${d * 2}'},
        ],
        'hours': [for (var h = 8; h <= 20; h++) {'HORA': h, 'TOTAL': '${h * 300}'}],
        'totals': {'VENDAS': 406, 'TOTAL': '329875.00', 'TICKET_MEDIO': '812.50', 'CLIENTES': 210, 'VENDAS_COM_CASHBACK': 40, 'VENDAS_COM_GERACAO': 120, 'CASHBACK_GERADO': '1624', 'CASHBACK_RESGATADO': '812', 'FATURAMENTO_COM_RESGATE': '30000'},
        'last': {'ULTIMA_VENDA': '2026-11-28'},
        'cohorts': {'NOVOS': 30, 'RECORRENTES': 180, 'RECOMPRA': 90, 'INATIVOS': 25},
        'prior': {'VENDAS': 380, 'TOTAL': '300000.00'},
      };
    }
    if (path == '/dashboard/cashback') {
      return {
        'rows': [{'day': '2026-11-01', 'generated': '162400', 'available': '80000', 'pending': '0', 'expired': '1000', 'redeemed': '81200'}],
      };
    }
    if (path == '/clients/summary') return {'total': 15230, 'birthdays': 312, 'active90': 4100, 'withCashback': 2200, 'whatsapp': 980};
    if (path == '/clients') return {'rows': [_client, {..._client, 'CODCLI': 8, 'WHATSAPP': 'Sem autorização registrada'}], 'more': true};
    if (RegExp(r'^/clients/\d+/cashback$').hasMatch(path)) {
      return {
        'balance': {'generated': '5000', 'available': '1250', 'pending': '0', 'expired': '250', 'redeemed': '3500'},
        'consent': {'promotional': true, 'transactional': true, 'opted_out': false},
        'credits': [{'branch': 1, 'expires_at': '2026-12-20', 'amount_cents': '1250'}],
        'messages': [{'name': 'Black Friday', 'status': 'accepted', 'provider_status': 'PENDING'}],
      };
    }
    if (RegExp(r'^/clients/\d+$').hasMatch(path)) {
      return {
        'client': _client,
        'metrics': {'COMPRAS': 12, 'TOTAL_GASTO': '1534.20', 'ULTIMA_COMPRA': '2026-11-20', 'DIAS_SEM_COMPRAR': 8, 'TICKET_MEDIO': '127.85', 'FREQUENCIA': '23.4545'},
        'sales': [for (var i = 0; i < 5; i++) {'DIA': '2026-11-2$i', 'ID_OE': 1000 + i, 'LOJA': 1, 'TOTAL': '127.85', 'DESCONTO': '0.00'}],
        'more': false,
      };
    }
    if (path == '/cashback') {
      return {
        'rows': [
          {'id': 1, 'branch': 1, 'customer': 7, 'sale_date': '2026-11-20', 'sale_id': 1000, 'sale_cents': '12785', 'amount_cents': '639', 'redeemed_cents': '0', 'remaining_cents': '639', 'expires_at': '2026-12-20', 'status': 'disponível', 'name': 'MARIA APARECIDA', 'phone': '(21) 99999-0000'},
          {'id': 2, 'branch': null, 'customer': 8, 'sale_date': '2026-10-02', 'sale_id': 900, 'sale_cents': '5000', 'amount_cents': '250', 'redeemed_cents': '250', 'remaining_cents': '0', 'expires_at': null, 'status': 'resgatado', 'name': null, 'phone': null},
        ],
        'more': false,
      };
    }
    if (path == '/cashback/operations') {
      return {
        'rows': [
          {'id': 1, 'kind': 'credit', 'customer': 7, 'sale_date': '2026-11-20', 'sale_id': 1000, 'amount_cents': '639', 'reference': null, 'created_at': '2026-11-28T14:00:00.000Z'},
          {'id': 2, 'kind': 'redemption', 'customer': 7, 'amount_cents': '500', 'reference': 'cupom 55', 'created_at': '2026-11-28T15:00:00.000Z'},
        ],
      };
    }
    if (path == '/rules') {
      return {
        'rows': [{'branch': 1, 'name': 'MATRIZ', 'enabled': true, 'percent': 5, 'sale_percent': 5, 'minimum_cents': '5000', 'validity_days': 30}],
      };
    }
    if (path == '/campaigns') {
      return {
        'rows': [{'id': '7d0b1f2e-1111-4a2b-8c3d-123456789abc', 'name': 'Reativação novembro', 'schedule_at': '2026-11-28T15:00:00.000Z', 'total': '120', 'queued': '20', 'sending': '0', 'accepted': '95', 'failed': '3', 'skipped': '2', 'unknown': '0'}],
      };
    }
    if (path == '/automations') return {'rows': [{'event': 'granted', 'enabled': true, 'days': 1, 'template': 'Olá {{nome}}, você ganhou cashback!'}]};
    throw StateError('Rota não simulada: $path');
  }

  @override
  Future<Json> post(String path, Object body) async => {'count': 0};

  @override
  Future<void> put(String path, Object body) async {}

  @override
  Future<Uint8List> download(String path, {Map<String, Object?>? query}) async => Uint8List(0);
}

final _pages = <String, Widget Function()>{
  'Dashboard': () => const DashboardPage(),
  'Clientes': () => const ClientsPage(),
  'Perfil': () => const ClientProfilePage(customerId: 7),
  'Cashback': () => const CashbackPage(customer: '7', saleDate: '2026-11-20', saleId: '1000'),
  'Regras': () => const RulesPage(),
  'Público': () => const AudiencePage(customer: '7'),
  'Automações': () => const AutomationsPage(),
  'Configurações': () => const SettingsPage(),
};

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  for (final (label, size) in [('desktop', const Size(1440, 900)), ('celular', const Size(390, 844))]) {
    for (final entry in _pages.entries) {
      testWidgets('${entry.key} renderiza sem overflow no $label', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ProviderScope(
          overrides: [
            satApiProvider.overrideWithValue(_FakeApi()),
            sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: AppShell(location: '/dashboard', child: entry.value()),
          ),
        ));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Rota não simulada'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });
    }
  }
}
