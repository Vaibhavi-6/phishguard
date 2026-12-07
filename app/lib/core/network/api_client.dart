import 'dart:convert';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../models/scan_result.dart';

class ApiClient {
  late final Dio _dio;

  ApiClient({String? customBaseUrl}) {
    _dio = Dio(
      BaseOptions(
        baseUrl: customBaseUrl ?? ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        error: true,
      ),
    );
  }

  void updateBaseUrl(String newUrl) {
    _dio.options.baseUrl = newUrl;
    ApiConstants.baseUrl = newUrl;
  }

  Future<ScanResult> analyzeLink(String url, {String lang = "en"}) async {
    try {
      final response = await _dio.post(
        ApiConstants.linkEndpoint,
        data: {
          'url': url,
          'source': 'direct',
          'lang': lang,
        },
      );
      return ScanResult.fromJson(response.data as Map<String, dynamic>, target: url);
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<ScanResult> analyzeText(String text, {String? sender, String lang = "en"}) async {
    try {
      final response = await _dio.post(
        ApiConstants.textEndpoint,
        data: {
          'text': text,
          if (sender != null) 'sender': sender,
          'lang': lang,
        },
      );
      return ScanResult.fromJson(response.data as Map<String, dynamic>, target: text);
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Map<String, dynamic>> analyzeVoice({String? transcript}) async {
    try {
      final response = await _dio.post(
        "/v1/analyze/voice",
        data: FormData.fromMap({
          if (transcript != null) 'transcript': transcript,
        }),
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<Map<String, dynamic>> checkGuard(String payee, double amount, List<String> recentScanIds) async {
    try {
      final response = await _dio.post(
        ApiConstants.guardCheckEndpoint,
        data: {
          'payee': payee,
          'amount': amount,
          'recent_scan_ids': recentScanIds,
        },
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  Future<bool> reportThreat(String scanId, String kind, {String? comment}) async {
    try {
      final response = await _dio.post(
        ApiConstants.reportEndpoint,
        data: {
          'scan_id': scanId,
          'kind': kind,
          if (comment != null) 'comment': comment,
        },
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> getMetrics() async {
    try {
      final response = await _dio.get(ApiConstants.metricsEndpoint);
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw _handleDioError(e);
    }
  }

  String _handleDioError(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return "Network connection timed out. Please check if PhishGuard backend server is running.";
    }
    if (error.type == DioExceptionType.connectionError) {
      return "Cannot connect to server at ${_dio.options.baseUrl}. Ensure backend is running.";
    }
    if (error.response != null) {
      final data = error.response?.data;
      if (data is Map && data.containsKey('detail')) {
        return data['detail'].toString();
      }
      return "Server returned error: ${error.response?.statusCode}";
    }
    return "Unexpected error occurred: ${error.message}";
  }
}
