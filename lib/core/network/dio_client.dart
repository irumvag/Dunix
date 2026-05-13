import 'package:dio/dio.dart';
import '../constants/api_endpoints.dart';

class DioClient {
  late final Dio client;

  DioClient() {
    client = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
  }

  /// Attach auth interceptor after auth provider is ready (called from auth init)
  void addInterceptor(Interceptor interceptor) {
    client.interceptors.add(interceptor);
  }
}
