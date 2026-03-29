import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../utils/api_constants.dart';
import '../utils/app_constants.dart';
import 'storage_service.dart';

class ApiClient {
  // FIX: late static — RobinaApp.navigatorKey se assign hoga main.dart mein
  static late GlobalKey<NavigatorState> navigatorKey;

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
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
          if (error.response?.statusCode == 401) {
            // Session expired — clear and redirect to login
            await StorageService.clearSession();
            _redirectToLogin();
          }
          return handler.next(error);
        },
      ),
    );

    return dio;
  }

  // Redirect to login screen from anywhere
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
    return await _createDio().get(path, queryParameters: params);
  }

  static Future<Response> post(String path, {dynamic data}) async {
    return await _createDio().post(path, data: data);
  }

  static Future<Response> put(String path, {dynamic data}) async {
    return await _createDio().put(path, data: data);
  }

  static Future<Response> delete(String path) async {
    return await _createDio().delete(path);
  }

  static Future<Response> uploadFile(
      String path,
      FormData formData,
      ) async {
    return await _createDio().post(
      path,
      data: formData,
      options: Options(
        headers: {'Content-Type': 'multipart/form-data'},
      ),
    );
  }
}