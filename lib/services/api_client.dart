import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../utils/api_constants.dart';
import '../utils/app_constants.dart';
import 'storage_service.dart';

class ApiClient {
  static late GlobalKey<NavigatorState> navigatorKey;

  static final Dio _dio = _initDio();

  static Dio _initDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 120), // Increased for video upload
        receiveTimeout: const Duration(seconds: 120),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await StorageService.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) async {
          final path = error.requestOptions.path;
          final status = error.response?.statusCode;

          if (status == 401) {
            final isCriticalAuth = path.contains('/auth/me') ||
                path.contains('/auth/login') ||
                path.contains('/auth/verify');

            if (isCriticalAuth) {
              await StorageService.clearSession();
              _redirectToLogin();
            }
          }

          return handler.next(error);
        },
      ),
    );

    return dio;
  }

  static void _redirectToLogin() {
    final context = navigatorKey.currentContext;
    if (context != null) {
      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.login,
            (route) => false,
      );
    }
  }

  static Future<Response> get(String path,
      {Map<String, dynamic>? params}) async {
    return await _dio.get(path, queryParameters: params);
  }

  static Future<Response> post(String path, {dynamic data}) async {
    return await _dio.post(path, data: data);
  }

  static Future<Response> put(String path, {dynamic data}) async {
    return await _dio.put(path, data: data);
  }

  static Future<Response> delete(String path) async {
    return await _dio.delete(path);
  }

  static Future<Response> uploadFile(
      String path, FormData formData) async {
    return await _dio.post(
      path,
      data: formData,
      options: Options(
        headers: {'Content-Type': 'multipart/form-data'},
        // Extra long timeouts for file uploads
        sendTimeout: const Duration(minutes: 5),
        receiveTimeout: const Duration(minutes: 5),
      ),
    );
  }
}