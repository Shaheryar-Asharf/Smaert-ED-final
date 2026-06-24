import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/message.dart';

class ApiService {
  ApiService({String? baseUrl})
      : baseUrl = baseUrl ?? defaultBaseUrl,
        _dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ?? defaultBaseUrl,
            connectTimeout: const Duration(seconds: 60),
            receiveTimeout: const Duration(seconds: 120),
          ),
        );

  static const String defaultBaseUrl = 'https://osamaaslam-smarted.hf.space';

  final String baseUrl;
  final Dio _dio;

  Future<bool> health() async {
    try {
      final r = await _dio.get('/health');
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<({String text, String language, String? error})> transcribe({
    required Uint8List bytes,
    required String mime,
    String? languageHint,
  }) async {
    try {
      final filename = mime.contains('webm') ? 'audio.webm' : 'audio.m4a';
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: DioMediaType.parse(mime),
        ),
        if (languageHint != null) 'language': languageHint,
      });
      final r = await _dio.post('/transcribe', data: form);
      final data = r.data as Map<String, dynamic>;
      return (
        text: (data['text'] as String?)?.trim() ?? '',
        language: (data['language'] as String?) ?? 'en',
        error: null,
      );
    } on DioException catch (e) {
      debugPrint('[API] transcribe err=${e.type} ${e.message}');
      final unreachable = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout;
      return (
        text: '',
        language: 'en',
        error: unreachable ? 'unreachable' : 'server',
      );
    }
  }

  Future<({String text, List<String> sources})> ask({
    required String query,
    required MessageLanguage language,
    String? model,
    List<Map<String, String>> history = const [],
  }) async {
    try {
      final r = await _dio.post(
        '/chat',
        data: {
          'query': query,
          'language': language.name,
          if (model != null) 'model': model,
          if (history.isNotEmpty) 'history': history,
        },
      );
      final data = r.data as Map<String, dynamic>;
      final answer = (data['answer'] as String?) ?? '';
      final sources = <String>[
        for (final s in (data['sources'] as List?) ?? const []) s.toString(),
      ];
      return (text: answer, sources: sources);
    } on DioException catch (e) {
      debugPrint('[API] ask err=${e.message}');
      return (
        text: 'I could not reach the knowledge base right now.',
        sources: const <String>[],
      );
    }
  }

  Stream<String> stream({
    required String query,
    required MessageLanguage language,
    String? model,
  }) async* {
    final response = await _dio.post<ResponseBody>(
      '/chat/stream',
      data: {
        'query': query,
        'language': language.name,
        if (model != null) 'model': model,
      },
      options: Options(responseType: ResponseType.stream),
    );

    final stream = response.data!.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in stream) {
      if (line.isEmpty) continue;
      final payload =
          line.startsWith('data:') ? line.substring(5).trim() : line;
      if (payload == '[DONE]') break;
      try {
        final json = jsonDecode(payload) as Map<String, dynamic>;
        final delta = json['delta'] as String?;
        if (delta != null) yield delta;
      } catch (_) {
        yield payload;
      }
    }
  }

  Future<bool> uploadPdf(
    String path,
    String filename, {
    bool replace = false,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(path, filename: filename),
        'replace': replace.toString(),
      });
      final r = await _dio.post('/upload', data: form);
      return r.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('[API] upload err=${e.message}');
      return false;
    }
  }

  Future<bool> uploadPdfBytes(
    Uint8List bytes,
    String filename, {
    bool replace = false,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'replace': replace.toString(),
      });
      final r = await _dio.post('/upload', data: form);
      return r.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('[API] upload (bytes) err=${e.message}');
      return false;
    }
  }

  Future<bool> clearIndex() async {
    try {
      final r = await _dio.post('/clear_index');
      return r.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('[API] clearIndex err=${e.message}');
      return false;
    }
  }
}
