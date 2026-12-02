import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../config/env.dart';
import '../format/formatters.dart';
import 'api_exception.dart';

const _retriedKey = 'sat.retried';

/// Dio configurado para o backend SAT (`<SAT_API_URL>/sat`), com token do Supabase,
/// renovação automática e tratamento de sessão expirada.
final satDioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(
    baseUrl: '${Env.satApiUrl}/sat',
    connectTimeout: const Duration(seconds: 15),
    sendTimeout: const Duration(seconds: 30),
    // Consultas ao ERP e exportações podem levar alguns segundos.
    receiveTimeout: const Duration(seconds: 90),
    headers: {'Accept': 'application/json'},
  ));
  final auth = ref.read(authControllerProvider.notifier);

  // A renovação simultânea é serializada no AuthController; um interceptor enfileirado
  // poderia travar ao repetir a requisição dentro do próprio onError.
  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) async {
      final token = await auth.validAccessToken();
      if (token == null) {
        return handler.reject(DioException(
          requestOptions: options,
          error: const ApiException(ApiException.sessionEnded, unauthorized: true),
        ));
      }
      options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    },
    onError: (error, handler) async {
      final options = error.requestOptions;
      if (error.response?.statusCode != 401 || options.extra[_retriedKey] == true) return handler.next(error);
      final rejected = (options.headers['Authorization'] as String? ?? '').replaceFirst('Bearer ', '');
      final token = await auth.recoverFromUnauthorized(rejected);
      if (token == null) return handler.next(error);
      options
        ..headers['Authorization'] = 'Bearer $token'
        ..extra[_retriedKey] = true;
      try {
        handler.resolve(await dio.fetch<dynamic>(options));
      } on DioException catch (retryError) {
        handler.next(retryError);
      }
    },
  ));
  return dio;
});

final satApiProvider = Provider<SatApi>((ref) => SatApi(ref.watch(satDioProvider)));

/// Ponto único de acesso HTTP. Converte falhas em [ApiException] e remove filtros vazios.
class SatApi {
  SatApi(this._dio);

  final Dio _dio;

  Future<Json> get(String path, {Map<String, Object?>? query}) async {
    final data = await _send<dynamic>('GET', path, query: query);
    return asJson(data);
  }

  Future<Json> post(String path, Object body) async => asJson(await _send<dynamic>('POST', path, body: body));

  Future<void> put(String path, Object body) => _send<dynamic>('PUT', path, body: body);

  Future<Uint8List> download(String path, {Map<String, Object?>? query}) async {
    final data = await _send<List<int>>('GET', path, query: query, responseType: ResponseType.bytes);
    return Uint8List.fromList(data ?? const []);
  }

  Future<T?> _send<T>(String method, String path, {Map<String, Object?>? query, Object? body, ResponseType? responseType}) async {
    try {
      final response = await _dio.request<T>(
        path,
        data: body,
        queryParameters: cleanQuery(query),
        options: Options(method: method, responseType: responseType, contentType: body == null ? null : 'application/json'),
      );
      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

/// Remove parâmetros nulos ou vazios, como o frontend React faz com os filtros.
Map<String, String> cleanQuery(Map<String, Object?>? query) {
  final result = <String, String>{};
  query?.forEach((key, value) {
    if (value == null) return;
    final text = value.toString().trim();
    if (text.isNotEmpty) result[key] = text;
  });
  return result;
}
