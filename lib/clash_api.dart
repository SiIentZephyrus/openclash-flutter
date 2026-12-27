import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

const _backgroundThreshold = 64 * 1024;

Map<String, dynamic> _decodeObject(String text) {
  final value = jsonDecode(text);
  if (value is! Map<String, dynamic>) throw const FormatException();
  return value;
}

FutureOr<Map<String, dynamic>> decodeObject(String text) =>
    text.length < _backgroundThreshold
    ? _decodeObject(text)
    : compute(_decodeObject, text, debugLabel: 'Controller JSON');

Map<String, dynamic> _decodeResponse(http.Response response) =>
    _decodeObject(response.body);

enum ApiFailure { unreachable, authentication, response }

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.failure});
  final String message;
  final int? statusCode;
  final ApiFailure? failure;
  @override
  String toString() => message;
}

class ClashApi {
  ClashApi(String address, this.secret, {http.Client? client})
    : base = validateAddress(address),
      _client = client ?? http.Client();
  final Uri base;
  final String secret;
  final http.Client _client;

  // Only share idempotent list reads. Health checks and mutations stay independent.
  final _pending = <String, Future<Map<String, dynamic>>>{};
  final _revisions = <String, int>{};
  int revision(String path) => _revisions[path] ?? 0;

  void invalidate(String path) {
    _pending.remove(path);
    _revisions[path] = revision(path) + 1;
  }

  Future<Map<String, dynamic>> readList(String path) {
    return _pending.putIfAbsent(path, () {
      final version = _revisions[path] = revision(path) + 1;
      return request('GET', path).whenComplete(() {
        if (revision(path) == version) _pending.remove(path);
      });
    });
  }

  static Uri validateAddress(String address) {
    final uri = Uri.tryParse(address.trim());
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ApiException('请输入完整控制器地址，例如 http://192.168.1.1:9090');
    }
    return uri.replace(path: uri.path.replaceAll(RegExp(r'/+$'), ''));
  }

  Uri uri(String path, [Map<String, String>? query]) =>
      base.replace(path: '${base.path}$path', queryParameters: query);

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 12),
    Future<void>? abortTrigger,
  }) async {
    final timeoutAbort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      uri(path, query),
      abortTrigger: abortTrigger == null
          ? timeoutAbort.future
          : Future.any([timeoutAbort.future, abortTrigger]),
    );
    request.headers.addAll({
      'Content-Type': 'application/json',
      if (secret.isNotEmpty) 'Authorization': 'Bearer $secret',
    });
    if (body != null) request.body = jsonEncode(body);
    try {
      final response =
          await (() async => http.Response.fromStream(
            await _client.send(request),
          ))().timeout(
            timeout,
            onTimeout: () {
              timeoutAbort.complete();
              throw TimeoutException('Controller request timed out', timeout);
            },
          );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          switch (response.statusCode) {
            401 || 403 => '认证失败，请检查 API Secret',
            404 => '接口不存在，请检查控制器地址和内核版本',
            _ => '请求失败（HTTP ${response.statusCode}）',
          },
          statusCode: response.statusCode,
          failure: response.statusCode == 401 || response.statusCode == 403
              ? ApiFailure.authentication
              : ApiFailure.response,
        );
      }
      if (response.bodyBytes.isEmpty) return {};
      if (response.bodyBytes.length >= _backgroundThreshold) {
        // Do not transfer the request (including cancellation state) to the worker.
        final payload = http.Response.bytes(
          response.bodyBytes,
          response.statusCode,
          headers: response.headers,
        );
        return await compute(
          _decodeResponse,
          payload,
          debugLabel: 'Controller HTTP',
        );
      }
      return _decodeResponse(response);
    } on TimeoutException {
      throw ApiException('连接超时，请检查路由器地址和网络', failure: ApiFailure.unreachable);
    } on http.ClientException {
      throw ApiException(
        '无法连接控制器，请检查网络、端口或浏览器跨域设置',
        failure: ApiFailure.unreachable,
      );
    } on FormatException {
      throw ApiException(
        '控制器返回了无效数据，请确认地址不是 LuCI 管理页面',
        failure: ApiFailure.response,
      );
    }
  }

  WebSocketChannel socket(
    String path, [
    Map<String, String> query = const {},
  ]) => WebSocketChannel.connect(
    uri(path, {
      ...query,
      if (secret.isNotEmpty) 'token': secret,
    }).replace(scheme: base.scheme == 'https' ? 'wss' : 'ws'),
  );

  void close() => _client.close();
}
