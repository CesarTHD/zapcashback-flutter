import 'package:dio/dio.dart';

/// Erro apresentado ao usuário. As mensagens seguem as do backend SAT quando ele as envia.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.unauthorized = false});

  final String message;
  final int? statusCode;

  /// Sessão inválida ou expirada (HTTP 401).
  final bool unauthorized;

  static const unavailable = 'A API do SAT Cashback está indisponível. Verifique sua conexão ou se o backend está em execução.';
  static const sessionEnded = 'Sua sessão expirou. Entre novamente.';

  factory ApiException.fromDio(DioException error) {
    final inner = error.error;
    if (inner is ApiException) return inner;
    final response = error.response;
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException('A API do SAT Cashback demorou para responder. Tente novamente.');
      case DioExceptionType.connectionError:
        return const ApiException(unavailable);
      case DioExceptionType.cancel:
        return const ApiException('Requisição cancelada.');
      default:
        break;
    }
    if (response == null) return const ApiException(unavailable);
    final status = response.statusCode ?? 0;
    if (status == 401) return const ApiException(sessionEnded, statusCode: 401, unauthorized: true);
    final message = _serverMessage(response.data);
    if (message != null) return ApiException(message, statusCode: status);
    return ApiException(status >= 500 ? unavailable : 'Falha ao consultar o SAT Cashback', statusCode: status);
  }

  static String? _serverMessage(dynamic data) {
    if (data is Map && data['error'] is String && (data['error'] as String).isNotEmpty) return data['error'] as String;
    return null;
  }

  @override
  String toString() => message;
}

/// Mensagem legível para qualquer erro capturado na interface.
String errorMessage(Object error) {
  if (error is ApiException) return error.message;
  if (error is DioException) return ApiException.fromDio(error).message;
  return 'Ocorreu um erro inesperado.';
}
