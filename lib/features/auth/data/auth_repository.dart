import 'package:dio/dio.dart';

import '../../../core/config/env.dart';
import '../../../core/format/formatters.dart';
import '../domain/auth_session.dart';

class AuthException implements Exception {
  const AuthException(this.message, {this.network = false});

  final String message;

  /// Falha de rede: a sessão salva continua válida até haver resposta do servidor.
  final bool network;

  @override
  String toString() => message;
}

/// Cliente mínimo do Supabase Auth (GoTrue) — mesmos endpoints usados pelo `supabase-js`.
class AuthRepository {
  AuthRepository({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: '${Env.supabaseUrl}/auth/v1',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 20),
              headers: {'apikey': Env.supabaseAnonKey, 'Content-Type': 'application/json'},
            ));

  final Dio _dio;

  /// O login aceita usuário ou e-mail; usuários sem "@" usam o domínio `@app.local`, como no frontend React.
  static String emailFor(String username) {
    final value = username.trim();
    return value.contains('@') ? value : '$value@app.local';
  }

  Future<AuthSession> signIn(String username, String password) => _token(
        'password',
        {'email': emailFor(username), 'password': password},
      );

  Future<AuthSession> refresh(String refreshToken) => _token('refresh_token', {'refresh_token': refreshToken});

  Future<void> signOut(String accessToken) async {
    try {
      await _dio.post<void>(
        '/logout',
        queryParameters: {'scope': 'local'},
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
      );
    } on DioException {
      // A sessão local é descartada mesmo se o servidor não responder.
    }
  }

  Future<AuthSession> _token(String grantType, Json body) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/token',
        queryParameters: {'grant_type': grantType},
        data: body,
      );
      return AuthSession.fromTokenResponse(response.data ?? const {});
    } on DioException catch (error) {
      throw _map(error);
    }
  }

  AuthException _map(DioException error) {
    final response = error.response;
    if (response == null) {
      return const AuthException('Serviço de autenticação indisponível. Verifique sua conexão.', network: true);
    }
    final data = asJson(response.data);
    final code = (data['error_code'] ?? data['error'])?.toString();
    switch (code) {
      case 'invalid_credentials':
      case 'invalid_grant':
        return const AuthException('Usuário ou senha inválidos.');
      case 'email_not_confirmed':
        return const AuthException('E-mail ainda não confirmado.');
      case 'refresh_token_not_found':
      case 'refresh_token_already_used':
      case 'session_not_found':
      case 'session_expired':
        return const AuthException('Sua sessão expirou. Entre novamente.');
      case 'over_request_rate_limit':
        return const AuthException('Muitas tentativas. Aguarde alguns instantes.');
    }
    if ((response.statusCode ?? 0) >= 500) {
      return const AuthException('Serviço de autenticação indisponível.', network: true);
    }
    final message = (data['msg'] ?? data['error_description'] ?? data['message'])?.toString();
    return AuthException(message?.isNotEmpty == true ? message! : 'Não foi possível autenticar.');
  }
}
