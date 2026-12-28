import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/api/config/api_constants.dart';
import '../../../core/api/core/api_exceptions.dart';
import 'qr_admin_token_storage.dart';

class QrAdminApiService {
  final Dio _dio;
  final QrAdminTokenStorage _tokenStorage;

  QrAdminApiService({
    QrAdminTokenStorage? tokenStorage,
    Dio? dio,
  })  : _tokenStorage = tokenStorage ?? const QrAdminTokenStorage(),
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: ApiConstants.baseUrl,
              connectTimeout: const Duration(milliseconds: ApiConstants.connectTimeout),
              receiveTimeout: const Duration(milliseconds: ApiConstants.receiveTimeout),
              headers: {
                if (kDebugMode || ApiConstants.baseUrl.contains('ngrok'))
                  'ngrok-skip-browser-warning': 'true',
                'Accept': 'application/json',
              },
            )) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStorage.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
      ),
    );
  }

  QrAdminTokenStorage get tokenStorage => _tokenStorage;

  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final response = await _dio.post('/qr-manager/login', data: {
        'email': email.trim(),
        'password': password.trim(),
      });
      final data = response.data as Map<String, dynamic>;
      final token = data['access_token'] as String?;
      if (token != null) {
        await _tokenStorage.saveToken(token);
      }
      return data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> getCodes({String? status, String? search}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;

      final response = await _dio.get('/qr-manager/codes', queryParameters: queryParams);
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> generateBatch({
    required int count,
    required String batchId,
    String? notes,
  }) async {
    try {
      final response = await _dio.post('/qr-manager/generate-batch', data: {
        'count': count,
        'batch_id': batchId,
        'notes': notes,
      });
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> assign({
    required String code,
    required String targetUrl,
    String? merchantName,
    String? locationLabel,
    String? notes,
    int? restaurantId,
  }) async {
    try {
      final response = await _dio.post('/qr-manager/assign', data: {
        'code': code,
        'target_url': targetUrl,
        'merchant_name': merchantName,
        'location_label': locationLabel,
        'notes': notes,
        'restaurant_id': restaurantId,
      });
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> updateStatus(String code, String status) async {
    try {
      final response = await _dio.patch('/qr-manager/codes/$code/status', data: {
        'status': status,
      });
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<Map<String, dynamic>> resolve(String code, {bool track = false}) async {
    try {
      final response = await _dio.get(
        '/qr-manager/resolve/$code',
        queryParameters: track ? {'track': 1} : null,
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Exception _handleError(DioException e) {
    final status = e.response?.statusCode;
    final message = e.response?.data is Map
        ? (e.response?.data['message'] as String?)
        : null;

    if (status == 401) {
      return UnauthorizedException(message ?? 'Non autorisé.');
    }
    if (status == 422) {
      return ValidationException(message ?? 'Données invalides.');
    }
    return ServerException(message ?? 'Erreur serveur (${e.message}).');
  }
}
