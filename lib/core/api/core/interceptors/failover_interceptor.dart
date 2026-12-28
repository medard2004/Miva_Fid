import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../config/api_constants.dart';

/// Intercepteur Dio assurant le failover automatique vers [ApiConstants.fallbackBaseUrl]
/// (serveur local via ngrok) lorsque le serveur principal (ex. Railway) est
/// injoignable (erreur réseau, timeout) ou renvoie une erreur serveur (5xx).
class FailoverInterceptor extends Interceptor {
  static const String _retriedKey = '_retriedWithFallback';

  final Dio _dio;

  FailoverInterceptor(this._dio);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.extra[_retriedKey] != true) {
      options.baseUrl = ApiConstants.baseUrl;
    }

    if (kDebugMode || options.baseUrl.contains('ngrok')) {
      options.headers['ngrok-skip-browser-warning'] = 'true';
    } else {
      options.headers.remove('ngrok-skip-browser-warning');
    }

    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    if (options.extra[_retriedKey] == true || !ApiConstants.hasFallback) {
      handler.next(err);
      return;
    }

    if (!_shouldFailover(err)) {
      handler.next(err);
      return;
    }

    ApiConstants.activateFallback();

    final fallbackBaseUrl = ApiConstants.fallbackBaseUrl;
    final retryHeaders = Map<String, dynamic>.from(options.headers);
    if (kDebugMode || fallbackBaseUrl.contains('ngrok')) {
      retryHeaders['ngrok-skip-browser-warning'] = 'true';
    } else {
      retryHeaders.remove('ngrok-skip-browser-warning');
    }

    final dynamic retryData =
        options.data is FormData ? (options.data as FormData).clone() : options.data;

    final retryOptions = options.copyWith(
      baseUrl: fallbackBaseUrl,
      headers: retryHeaders,
      data: retryData,
      extra: {
        ...options.extra,
        _retriedKey: true,
      },
    );

    try {
      final response = await _dio.fetch<dynamic>(retryOptions);
      handler.resolve(response);
    } on DioException catch (fallbackError) {
      handler.next(fallbackError);
    }
  }

  bool _shouldFailover(DioException err) {
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError ||
        (err.response == null && err.type == DioExceptionType.unknown)) {
      return true;
    }

    if (err.type == DioExceptionType.badResponse) {
      final status = err.response?.statusCode ?? 0;
      return status >= 500;
    }

    return false;
  }
}
