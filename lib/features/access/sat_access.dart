import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/formatters.dart';
import '../../core/network/api_client.dart';
import '../auth/presentation/auth_controller.dart';

/// Escopo do usuário no SAT (`GET /sat/access`), derivado de `app_metadata.sat` no Supabase.
/// A autorização efetiva é sempre aplicada pelo backend; aqui ela só orienta a interface.
class SatAccess {
  const SatAccess({required this.role, required this.branches, required this.erpWrite});

  final String role;

  /// `null` = acesso a toda a rede.
  final List<int>? branches;

  /// Lançamento e resgate no ERP habilitados no backend (`SAT_ERP_WRITE`).
  final bool erpWrite;

  factory SatAccess.fromJson(Json json) => SatAccess(
        role: json['role']?.toString() ?? '',
        branches: json['branches'] is List ? (json['branches'] as List).map((b) => asInt(b)!).toList() : null,
        erpWrite: json['erpWrite'] == true,
      );

  bool get isAdmin => role == 'admin';
  bool get canOperate => role == 'admin' || role == 'operator';
  bool get isNetworkAdmin => isAdmin && branches == null;
  bool get canWriteErp => erpWrite && canOperate;

  String get roleLabel => switch (role) {
        'admin' => 'Administrador',
        'operator' => 'Operador',
        'reader' => 'Leitura',
        'pdv' => 'PDV',
        _ => role.isEmpty ? '—' : role,
      };

  String get branchesLabel => branches == null ? 'Toda a rede' : branches!.map((b) => 'Filial $b').join(', ');
}

final satAccessProvider = FutureProvider<SatAccess>((ref) async {
  // Recarrega quando o usuário muda.
  ref.watch(authControllerProvider.select((state) => state.user?.id));
  return SatAccess.fromJson(await ref.watch(satApiProvider).get('/access'));
});
