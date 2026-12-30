import 'dart:io';

/// Chạy bản web đã build và chuyển /api, /media sang server Flask.
///
///   dart run tool/serve.dart [cổng] [địa chỉ Flask]
Future<void> main(List<String> args) async {
  final port = args.isEmpty ? 8080 : int.parse(args[0]);
  final target = Uri.parse(args.length > 1 ? args[1] : 'http://127.0.0.1:5000');
  final root = Directory('build/web').absolute;
  if (!root.existsSync()) {
    stderr.writeln('Chưa có build/web. Hãy chạy: flutter build web');
    exit(1);
  }
  final client = HttpClient()..autoUncompress = false;
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('Raiku Flutter: http://127.0.0.1:$port (Flask: $target)');
  await for (final request in server) {
    _handle(request, client, target, root).catchError((Object e) {
      stderr.writeln('${request.uri.path}: $e');
      try {
        request.response.statusCode = HttpStatus.badGateway;
      } on StateError {
        // Header đã gửi đi rồi.
      }
      request.response.close().ignore();
    });
  }
}

const _hopHeaders = {
  'host',
  'connection',
  'transfer-encoding',
  'content-length',
};
const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'wasm': 'application/wasm',
  'svg': 'image/svg+xml',
  'png': 'image/png',
  'webp': 'image/webp',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
};

Future<void> _handle(
  HttpRequest request,
  HttpClient client,
  Uri target,
  Directory root,
) async {
  final path = request.uri.path, response = request.response;
  if (path.startsWith('/api/') || path.startsWith('/media/')) {
    final out = await client.openUrl(
      request.method,
      target.replace(
        path: path,
        query: request.uri.hasQuery ? request.uri.query : null,
      ),
    );
    out.followRedirects = false;
    request.headers.forEach((name, values) {
      if (!_hopHeaders.contains(name)) out.headers.set(name, values);
    });
    out.contentLength = request.contentLength;
    await out.addStream(request);
    final reply = await out.close();
    response.statusCode = reply.statusCode;
    reply.headers.forEach((name, values) {
      if (!_hopHeaders.contains(name)) response.headers.set(name, values);
    });
    await reply.pipe(response);
    return;
  }
  // Mọi đường dẫn của ứng dụng đều trả về index.html, giống Flask.
  final segments = request.uri.pathSegments.where((s) => s.isNotEmpty).toList();
  final safe = !segments.any((s) => s == '..' || s.contains(RegExp(r'[\\:/]')));
  var file = File('${root.path}/${segments.join('/')}');
  if (!safe || segments.isEmpty || !file.existsSync()) {
    if (segments.isNotEmpty && segments.last.contains('.')) {
      response.statusCode = HttpStatus.notFound;
      return response.close();
    }
    file = File('${root.path}/index.html');
  }
  response.headers.set(
    HttpHeaders.contentTypeHeader,
    _types[file.path.split('.').last] ?? 'application/octet-stream',
  );
  response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
  await file.openRead().pipe(response);
}
