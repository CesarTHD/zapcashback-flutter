import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sat_cashback/core/network/api_exception.dart';

DioException _response(int status, dynamic data) {
  final options = RequestOptions(path: '/sat/clients');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: status, data: data),
  );
}

void main() {
  test('usa a mensagem de erro do backend SAT', () {
    final error = ApiException.fromDio(_response(409, {'error': 'O registro está em uso no ERP. Tente novamente em instantes.'}));
    expect(error.message, contains('em uso no ERP'));
    expect(error.statusCode, 409);
  });

  test('401 indica sessão expirada', () {
    final error = ApiException.fromDio(_response(401, {'error': 'Invalid token'}));
    expect(error.unauthorized, isTrue);
    expect(error.message, ApiException.sessionEnded);
  });

  test('5xx sem mensagem e falha de conexão indicam indisponibilidade', () {
    expect(ApiException.fromDio(_response(502, '<html>')).message, ApiException.unavailable);
    final offline = DioException(requestOptions: RequestOptions(path: '/'), type: DioExceptionType.connectionError);
    expect(ApiException.fromDio(offline).message, ApiException.unavailable);
  });

  test('timeout tem mensagem própria e 4xx genérico tem fallback', () {
    final timeout = DioException(requestOptions: RequestOptions(path: '/'), type: DioExceptionType.receiveTimeout);
    expect(ApiException.fromDio(timeout).message, contains('demorou'));
    expect(ApiException.fromDio(_response(404, null)).message, 'Falha ao consultar o SAT Cashback');
  });

  test('preserva ApiException lançada por interceptor', () {
    final inner = DioException(
      requestOptions: RequestOptions(path: '/'),
      error: const ApiException(ApiException.sessionEnded, unauthorized: true),
    );
    expect(ApiException.fromDio(inner).unauthorized, isTrue);
    expect(errorMessage(StateError('x')), 'Ocorreu um erro inesperado.');
  });
}
