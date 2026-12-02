import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_client.dart';
import '../../clients/data/clients_repository.dart';

typedef CampaignMessagesQuery = ({String id, int offset});

/// Eventos aceitos por `PUT /sat/automations/:event`.
const automationNames = <String, String>{
  'granted': 'Cashback gerado',
  'released': 'Cashback liberado',
  'expiring': 'Cashback próximo do vencimento',
  'expired': 'Cashback expirado',
  'inactive': 'Cliente sem comprar',
  'birthday': 'Aniversário do cliente',
};

/// Status da fila de mensagens SAT.
const queueStatusLabels = <String, String>{
  'queued': 'Na fila',
  'sending': 'Em envio',
  'accepted': 'Aceita pela API',
  'failed': 'Falhou',
  'skipped': 'Ignorada',
  'unknown': 'Indeterminada',
};

class MarketingRepository {
  MarketingRepository(this._api);

  final SatApi _api;

  /// Conta destinatários elegíveis (telefone + autorização promocional + filtros).
  Future<int> previewAudience(Map<String, String> filters) async => asInt((await _api.post('/audiences/preview', filters))['count']) ?? 0;

  /// Agenda a campanha. O `id` (UUID v4) torna o envio idempotente.
  Future<int> queueCampaign({
    required String id,
    required String name,
    required String template,
    required String scheduleAt,
    required Map<String, String> filters,
  }) async {
    final result = await _api.post('/campaigns', {
      'id': id,
      'name': name,
      'template': template,
      'scheduleAt': scheduleAt,
      'filters': filters,
    });
    return asInt(result['recipients']) ?? 0;
  }

  Future<List<Json>> campaigns() async => asJsonList((await _api.get('/campaigns'))['rows']);

  Future<PageResult> campaignMessages(CampaignMessagesQuery query) async =>
      PageResult.fromJson(await _api.get('/campaigns/${query.id}/messages', query: {'offset': query.offset}));

  Future<List<Json>> automations() async => asJsonList((await _api.get('/automations'))['rows']);

  Future<void> saveAutomation(String event, {required bool enabled, required String template, required int days}) =>
      _api.put('/automations/$event', {'enabled': enabled, 'template': template, 'days': days});
}

final marketingRepositoryProvider = Provider((ref) => MarketingRepository(ref.watch(satApiProvider)));

final campaignsProvider = FutureProvider.autoDispose<List<Json>>((ref) => ref.watch(marketingRepositoryProvider).campaigns());

final campaignMessagesProvider = FutureProvider.autoDispose.family<PageResult, CampaignMessagesQuery>(
  (ref, query) => ref.watch(marketingRepositoryProvider).campaignMessages(query),
);

final automationsProvider = FutureProvider.autoDispose<List<Json>>((ref) => ref.watch(marketingRepositoryProvider).automations());

/// Prévia da mensagem com campos ilustrativos (as variáveis reais são preenchidas no backend).
String previewTemplate(String template) =>
    template.replaceAll('{{nome}}', '[Nome do cliente]').replaceAll('{{saldo_cashback}}', '[Saldo em reais]');
