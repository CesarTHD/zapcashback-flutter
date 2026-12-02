import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_client.dart';
import '../domain/dashboard_models.dart';

typedef DashboardQuery = ({String start, String end, int? branch});

class DashboardRepository {
  DashboardRepository(this._api);

  final SatApi _api;

  Map<String, Object?> _params(DashboardQuery query) => {'start': query.start, 'end': query.end, 'branch': query.branch};

  /// `GET /sat/dashboard` — indicadores de vendas do ERP.
  Future<DashboardData> sales(DashboardQuery query) async => DashboardData.fromJson(await _api.get('/dashboard', query: _params(query)));

  /// `GET /sat/dashboard/cashback` — créditos agrupados pela data da venda (centavos).
  Future<List<Json>> cashback(DashboardQuery query) async =>
      asJsonList((await _api.get('/dashboard/cashback', query: _params(query)))['rows']);
}

final dashboardRepositoryProvider = Provider((ref) => DashboardRepository(ref.watch(satApiProvider)));

final dashboardProvider = FutureProvider.autoDispose.family<DashboardData, DashboardQuery>(
  (ref, query) => ref.watch(dashboardRepositoryProvider).sales(query),
);

final dashboardCashbackProvider = FutureProvider.autoDispose.family<List<Json>, DashboardQuery>(
  (ref, query) => ref.watch(dashboardRepositoryProvider).cashback(query),
);
