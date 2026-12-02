import '../../../core/format/formatters.dart';

class AuthUser {
  const AuthUser({required this.id, this.email});

  final String id;
  final String? email;

  factory AuthUser.fromJson(Json json) => AuthUser(id: json['id'] as String, email: json['email'] as String?);

  Json toJson() => {'id': id, 'email': email};
}

/// Sessão do Supabase Auth, a mesma usada pelo frontend React e validada pelo backend.
class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final AuthUser user;

  /// Renova com antecedência para não enviar um token prestes a expirar.
  bool expiresSoon([DateTime? now]) => !(now ?? DateTime.now()).isBefore(expiresAt.subtract(const Duration(seconds: 60)));

  /// Resposta de `/auth/v1/token` (senha ou refresh token).
  factory AuthSession.fromTokenResponse(Json json, {DateTime? now}) {
    final expiresAt = asInt(json['expires_at']);
    final expiresIn = asInt(json['expires_in']) ?? 3600;
    return AuthSession(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      expiresAt: expiresAt != null
          ? DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000)
          : (now ?? DateTime.now()).add(Duration(seconds: expiresIn)),
      user: AuthUser.fromJson(asJson(json['user'])),
    );
  }

  factory AuthSession.fromJson(Json json) => AuthSession(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        expiresAt: DateTime.parse(json['expiresAt'] as String),
        user: AuthUser.fromJson(asJson(json['user'])),
      );

  Json toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'expiresAt': expiresAt.toUtc().toIso8601String(),
        'user': user.toJson(),
      };
}
