import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Đổi server khi build: --dart-define=API_URL=http://192.168.1.10:5000
const _configured = String.fromEnvironment('API_URL');

/// Web dùng chung địa chỉ với trang; máy ảo Android thấy máy tính ở 10.0.2.2.
String defaultServer() {
  if (_configured.isNotEmpty) return _configured.replaceAll(RegExp(r'/+$'), '');
  if (kIsWeb) return Uri.base.origin;
  if (defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:5000';
  }
  return 'http://127.0.0.1:5000';
}

class ApiException implements Exception {
  ApiException([this.status, this.message]);
  final int? status;
  final String? message;
  @override
  String toString() => 'ApiException($status, $message)';
}

class Api {
  Api({http.Client? client, String? server})
    : client = client ?? http.Client(),
      server = server ?? defaultServer();
  final http.Client client;
  final String server;

  /// Lấy token hiện tại; AuthService gán khi khởi tạo.
  String? Function() token = () => null;

  Uri uri(String path) => Uri.parse('$server/api$path');

  /// Ghép địa chỉ server cho đường dẫn tương đối như /media/abc.webp.
  String absolute(String url) => url.startsWith('/') ? '$server$url' : url;

  Future<dynamic> get(String path, {bool auth = false}) =>
      send('GET', path, auth: auth);
  Future<dynamic> post(String path, Object? body, {bool auth = false}) =>
      send('POST', path, body: body, auth: auth);
  Future<dynamic> put(String path, Object? body) =>
      send('PUT', path, body: body, auth: true);
  Future<dynamic> delete(String path) => send('DELETE', path, auth: true);

  Future<dynamic> send(
    String method,
    String path, {
    Object? body,
    bool auth = false,
    String? bearer,
    Map<String, String> headers = const {},
  }) {
    final request = http.Request(method, uri(path));
    request.headers.addAll(headers);
    final value = bearer ?? (auth ? token() : null);
    if (value != null) request.headers['Authorization'] = 'Bearer $value';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _run(request, const Duration(seconds: 30));
  }

  Future<dynamic> upload(
    String path,
    List<({String name, Uint8List bytes})> files,
  ) {
    final request = http.MultipartRequest('POST', uri(path));
    final value = token();
    if (value != null) request.headers['Authorization'] = 'Bearer $value';
    for (final f in files) {
      request.files.add(
        http.MultipartFile.fromBytes('files', f.bytes, filename: f.name),
      );
    }
    return _run(request, const Duration(minutes: 5));
  }

  Future<dynamic> _run(http.BaseRequest request, Duration timeout) async {
    final http.Response response;
    try {
      response = await (() async => http.Response.fromStream(
        await client.send(request),
      ))().timeout(timeout);
    } on TimeoutException {
      throw ApiException();
    } on http.ClientException {
      throw ApiException();
    }
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      data = null;
    }
    if (response.statusCode >= 400) {
      throw ApiException(
        response.statusCode,
        data is Map ? (data['message'] ?? data['msg'])?.toString() : null,
      );
    }
    return data;
  }
}
