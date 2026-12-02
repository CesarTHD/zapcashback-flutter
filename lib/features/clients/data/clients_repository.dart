import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_client.dart';

/// Página de 50 linhas com indicador de próxima página, formato usado pela API.
class PageResult {
  const PageResult(this.rows, this.more);

  final List<Json> rows;
  final bool more;

  factory PageResult.fromJson(Json json) => PageResult(asJsonList(json['rows']), json['more'] == true);
}

typedef ClientQuery = ({String q, String city, String sort, int offset});
typedef ClientDetailQuery = ({int id, int offset});
typedef SaleItemsQuery = ({int customer, String date, int sale});

class ClientDetail {
  const ClientDetail({required this.client, required this.metrics, required this.sales, required this.more});

  final Json client;
  final Json metrics;
  final List<Json> sales;
  final bool more;

  factory ClientDetail.fromJson(Json json) => ClientDetail(
        client: asJson(json['client']),
        metrics: asJson(json['metrics']),
        sales: asJsonList(json['sales']),
        more: json['more'] == true,
      );
}

class Consent {
  const Consent({required this.promotional, required this.transactional, required this.optedOut});

  final bool promotional;
  final bool transactional;
  final bool optedOut;

  factory Consent.fromJson(Json json) => Consent(
        promotional: json['promotional'] == true,
        transactional: json['transactional'] == true,
        optedOut: json['opted_out'] == true,
      );

  String get label => optedOut
      ? 'Descadastrado'
      : promotional
          ? 'Autorizado'
          : 'Sem autorização registrada';
}

/// Carteira de cashback do cliente (`GET /sat/clients/:id/cashback`). Valores em centavos.
class ClientWallet {
  const ClientWallet({required this.balance, required this.credits, required this.messages, required this.consent});

  final Json balance;
  final List<Json> credits;
  final List<Json> messages;
  final Consent? consent;

  num get availableCents => asNum(balance['available']) ?? 0;

  factory ClientWallet.fromJson(Json json) => ClientWallet(
        balance: asJson(json['balance']),
        credits: asJsonList(json['credits']),
        messages: asJsonList(json['messages']),
        consent: json['consent'] is Map ? Consent.fromJson(asJson(json['consent'])) : null,
      );
}

class ClientsSummary {
  const ClientsSummary({required this.total, required this.birthdays, required this.active90, required this.withCashback, this.whatsapp});

  final num? total;
  final num? birthdays;
  final num? active90;
  final num? withCashback;
  final num? whatsapp;

  factory ClientsSummary.fromJson(Json json) => ClientsSummary(
        total: asNum(json['total']),
        birthdays: asNum(json['birthdays']),
        active90: asNum(json['active90']),
        withCashback: asNum(json['withCashback']),
        whatsapp: asNum(json['whatsapp']),
      );
}

class ClientsRepository {
  ClientsRepository(this._api);

  final SatApi _api;

  Future<PageResult> list(ClientQuery query) async => PageResult.fromJson(
      await _api.get('/clients', query: {'q': query.q, 'city': query.city, 'sort': query.sort, 'offset': query.offset}));

  Future<ClientsSummary> summary() async => ClientsSummary.fromJson(await _api.get('/clients/summary'));

  /// Exportação filtrada (até 5.000 clientes), em `csv` ou `xlsx`.
  Future<Uint8List> export(String format, {required String q, required String city, required String sort}) =>
      _api.download('/clients/export.$format', query: {'q': q, 'city': city, 'sort': sort});

  Future<ClientDetail> detail(ClientDetailQuery query) async =>
      ClientDetail.fromJson(await _api.get('/clients/${query.id}', query: {'offset': query.offset}));

  Future<ClientWallet> wallet(int id) async => ClientWallet.fromJson(await _api.get('/clients/$id/cashback'));

  Future<PageResult> saleItems(SaleItemsQuery query) async =>
      PageResult.fromJson(await _api.get('/clients/${query.customer}/sales/${query.date}/${query.sale}/items'));

  /// Autorizações e oposição auditadas (administrador da rede).
  Future<void> saveConsent(int id,
          {required bool promotional, required bool transactional, required bool optedOut, required String evidence}) =>
      _api.put('/clients/$id/consent', {
        'promotional': promotional,
        'transactional': transactional,
        'optedOut': optedOut,
        'evidence': evidence,
      });
}

final clientsRepositoryProvider = Provider((ref) => ClientsRepository(ref.watch(satApiProvider)));

final clientsPageProvider = FutureProvider.autoDispose.family<PageResult, ClientQuery>(
  (ref, query) => ref.watch(clientsRepositoryProvider).list(query),
);

final clientsSummaryProvider = FutureProvider.autoDispose<ClientsSummary>((ref) => ref.watch(clientsRepositoryProvider).summary());

final clientDetailProvider = FutureProvider.autoDispose.family<ClientDetail, ClientDetailQuery>(
  (ref, query) => ref.watch(clientsRepositoryProvider).detail(query),
);

final clientWalletProvider = FutureProvider.autoDispose.family<ClientWallet, int>(
  (ref, id) => ref.watch(clientsRepositoryProvider).wallet(id),
);

final saleItemsProvider = FutureProvider.autoDispose.family<PageResult, SaleItemsQuery>(
  (ref, query) => ref.watch(clientsRepositoryProvider).saleItems(query),
);
