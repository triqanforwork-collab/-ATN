import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/session.dart';

/// Địa chỉ máy chủ. Máy chủ thật: thêm `--dart-define=API_URL=https://...` khi build.
/// Máy ảo Android gọi máy tính đang chạy nó bằng địa chỉ 10.0.2.2.
final String _defaultServer = const String.fromEnvironment('API_URL') != ''
    ? const String.fromEnvironment('API_URL')
    : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? 'http://10.0.2.2:8000'
    : 'http://127.0.0.1:8000';

/// Lỗi máy chủ báo về; [message] là câu tiếng Việt hiện được cho người học.
class ApiException implements Exception {
  /// Mã HTTP; 0 là không tới được máy chủ.
  final int status;
  final String code;
  final String message;

  /// Lượt nói máy chủ đã lưu nhưng AI chưa trả lời được (`llm_unavailable`).
  final Turn? savedTurn;

  const ApiException(this.status, this.code, this.message, [this.savedTurn]);

  @override
  String toString() => 'ApiException($status, $code)';
}

/// Phần gửi lời gọi và báo lỗi, dùng chung cho ứng dụng người học ([Api]) và web
/// quản trị.
class ApiClient {
  ApiClient([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;

  /// Lời gọi trả về một đối tượng JSON; không có nội dung thì trả {}.
  Future<Map<String, dynamic>> call(
    String method,
    String path,
    Map<String, dynamic>? body, [
    String? token,
    Duration timeout = _timeout,
  ]) async =>
      await send(request(method, path, body), token, timeout)
          as Map<String, dynamic>? ??
      {};

  Uri url(String path) => Uri.parse('$_defaultServer/api/v1$path');

  http.Request request(
    String method,
    String path,
    Map<String, dynamic>? body,
  ) => http.Request(method, url(path))
    ..headers['Content-Type'] = 'application/json'
    ..body = body == null ? '' : jsonEncode(body);

  static const _timeout = Duration(seconds: 15);

  /// Gửi một lời gọi, trả về JSON đã giải mã, null khi không có nội dung.
  /// Mọi lỗi đều thành [ApiException].
  Future<Object?> send(
    http.BaseRequest request, [
    String? token,
    Duration timeout = _timeout,
  ]) async => _decode(await bytes(request, token, timeout));

  /// Như [send] nhưng trả về nguyên nội dung, cho tệp tải về.
  Future<Uint8List> bytes(
    http.BaseRequest request, [
    String? token,
    Duration timeout = _timeout,
  ]) async {
    if (token != null) request.headers['Authorization'] = 'Bearer $token';

    final http.Response response;
    try {
      // Hạn chờ tính cho cả lúc gửi, không chỉ lúc nhận câu trả lời.
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on Exception {
      throw const ApiException(
        0,
        'offline',
        'Không kết nối được máy chủ. Bạn kiểm tra mạng rồi thử lại nhé.',
      );
    }
    if (response.statusCode >= 400) {
      final json = _decode(response.bodyBytes);
      final error = json is Map<String, dynamic>
          ? json
          : const <String, dynamic>{};
      throw ApiException(
        response.statusCode,
        error['code'] as String? ?? 'unknown',
        error['message_vi'] as String? ?? 'Máy chủ gặp lỗi. Bạn thử lại sau.',
        error.containsKey('turn_id') ? Turn.fromJson(error) : null,
      );
    }
    return response.bodyBytes;
  }

  Object? _decode(Uint8List body) {
    if (body.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(body));
    } on FormatException {
      return null; // máy chủ trung gian trả trang HTML chẳng hạn
    }
  }
}
