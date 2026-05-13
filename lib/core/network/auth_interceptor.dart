import 'package:dio/dio.dart';
import '../storage/secure_storage_service.dart';
import '../constants/api_endpoints.dart';

class AuthInterceptor extends Interceptor {
  final SecureStorageService _storage;
  final Dio _dio;
  bool _isRefreshing = false;

  AuthInterceptor(this._storage, this._dio);

  // 1. Attach Bearer token to every request
  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _storage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  // 2. On 401 → try refresh → retry original request
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401 && !_isRefreshing) {
      _isRefreshing = true;
      try {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          // Attach new token and retry
          final newToken = await _storage.getAccessToken();
          err.requestOptions.headers['Authorization'] = 'Bearer $newToken';
          final retry = await _dio.fetch(err.requestOptions);
          _isRefreshing = false;
          return handler.resolve(retry);
        }
      } catch (_) {
        // Refresh failed — clear session, let app redirect to login
        await _storage.clearAll();
      }
      _isRefreshing = false;
    }
    handler.next(err);
  }

  Future<bool> _tryRefreshToken() async {
    final refresh = await _storage.getRefreshToken();
    if (refresh == null) return false;
    try {
      final res = await _dio.post(
        ApiEndpoints.refresh,
        data: {'refreshToken': refresh},
        options: Options(headers: {'Authorization': ''}), // no auth header
      );
      await _storage.saveTokens(
        res.data['accessToken'] as String,
        res.data['refreshToken'] as String,
      );
      return true;
    } catch (_) {
      await _storage.clearAll();
      return false;
    }
  }
}
