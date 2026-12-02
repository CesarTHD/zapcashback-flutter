import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_client.dart';
import '../../clients/data/clients_repository.dart';

typedef CashbackQuery = ({
  int? customer,
  String q,
  String branch,
  String start,
  String end,
  String status,
  int offset,
});

const cashbackStatuses = ['disponível', 'expirado', 'resgatado', 'cancelado', 'indefinido'];

/// Simulação do lançamento calculada pelo backend com a regra da loja no ERP.
/// Valores monetários em centavos, enviados como texto.
class CreditQuote {
  const CreditQuote(this.json);

  final Json json;

  int? get customer => asInt(json['customer']);
  String? get name => asText(json['name']);
  dynamic get branch => json['branch'];
  String get saleCents => '${json['saleCents']}';
  String get redeemedCents => '${json['redeemedCents'] ?? 0}';
  num get percent => asNum(json['percent']) ?? 0;

  /// Repetido na confirmação para garantir que o valor gravado é o simulado.
  String get creditCents => '${json['creditCents']}';
  int? get validityDays => asInt(json['validityDays']);
  String? get expiresOn => asText(json['expiresOn']);
  String get availableCents => '${json['availableCents'] ?? 0}';
  int? get code => asInt(json['code']);
}

class CashbackRepository {
  CashbackRepository(this._api);

  final SatApi _api;

  /// Extrato de `CLIENTES_CASHBACK` (`GET /sat/cashback`).
  Future<PageResult> statement(CashbackQuery query) async => PageResult.fromJson(await _api.get('/cashback', query: {
        'customer': query.customer,
        'q': query.q,
        'branch': query.branch,
        'start': query.start,
        'end': query.end,
        'status': query.status,
        'offset': query.offset,
      }));

  Future<List<Json>> operations(int? customer) async =>
      asJsonList((await _api.get('/cashback/operations', query: {'customer': customer}))['rows']);

  Future<CreditQuote> preview({required String date, required String saleId}) async =>
      CreditQuote(await _api.post('/cashback/preview', {'date': date, 'saleId': saleId}));

  Future<CreditQuote> launch({required String date, required String saleId, required String creditCents}) async =>
      CreditQuote(await _api.post('/cashback', {'date': date, 'saleId': saleId, 'creditCents': creditCents}));

  Future<Json> redeem({required String customer, required int amountCents, String? reference}) => _api.post(
        '/cashback/redemptions',
        {'customer': customer, 'amountCents': amountCents, if (reference != null && reference.isNotEmpty) 'reference': reference},
      );

  Future<List<Json>> rules() async => asJsonList((await _api.get('/rules'))['rows']);
}

final cashbackRepositoryProvider = Provider((ref) => CashbackRepository(ref.watch(satApiProvider)));

final cashbackStatementProvider = FutureProvider.autoDispose.family<PageResult, CashbackQuery>(
  (ref, query) => ref.watch(cashbackRepositoryProvider).statement(query),
);

final cashbackOperationsProvider = FutureProvider.autoDispose.family<List<Json>, int?>(
  (ref, customer) => ref.watch(cashbackRepositoryProvider).operations(customer),
);

final cashbackRulesProvider = FutureProvider.autoDispose<List<Json>>((ref) => ref.watch(cashbackRepositoryProvider).rules());

/// Recarrega o que depende de saldos depois de um lançamento ou resgate.
void refreshCashbackData(WidgetRef ref) {
  ref.invalidate(cashbackStatementProvider);
  ref.invalidate(cashbackOperationsProvider);
  ref.invalidate(clientWalletProvider);
  ref.invalidate(clientsPageProvider);
  ref.invalidate(clientsSummaryProvider);
}
