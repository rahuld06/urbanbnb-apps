import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';

/// An error the server (or the network) gave us, worded for people.
class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.fieldErrors = const {}, this.code});

  final String message;
  final int status;
  final String? code;
  final Map<String, List<String>> fieldErrors;

  bool get isUnauthorized => status == 401;
  bool get isValidation => status == 422;

  /// First message for a form field, if the server rejected it.
  String? field(String name) {
    final list = fieldErrors[name];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  @override
  String toString() => message;
}

/// A file to upload in a multipart request.
class UploadFile {
  UploadFile(this.field, this.path, {this.filename});
  final String field;
  final String path;
  final String? filename;
}

/// Thin JSON client over the UrbanBnB API (Laravel + Sanctum bearer tokens).
class ApiClient {
  ApiClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  String? token;

  /// Called when the server says the token is no longer valid.
  void Function()? onUnauthorized;

  static const _timeout = Duration(seconds: 30);

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final base = path.startsWith('http') ? path : '${AppConfig.apiBase}$path';
    final uri = Uri.parse(base);
    if (query == null || query.isEmpty) return uri;
    final q = <String, String>{...uri.queryParameters};
    query.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) q[k] = '$v';
    });
    return uri.replace(queryParameters: q);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _http.get(_uri(path, query), headers: _headers));

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send(() => _http.post(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body ?? const {}),
      ));

  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) => _send(() => _http.patch(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body ?? const {}),
      ));

  Future<dynamic> put(String path, [Map<String, dynamic>? body]) => _send(() => _http.put(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body ?? const {}),
      ));

  Future<dynamic> delete(String path, [Map<String, dynamic>? body]) => _send(() => _http.delete(
        _uri(path),
        headers: body == null ? _headers : {..._headers, 'Content-Type': 'application/json'},
        body: body == null ? null : jsonEncode(body),
      ));

  /// Multipart POST for photos and documents. Array fields use "name[]".
  Future<dynamic> upload(String path, {Map<String, String> fields = const {}, List<UploadFile> files = const []}) {
    return _send(() async {
      final req = http.MultipartRequest('POST', _uri(path))
        ..headers.addAll(_headers)
        ..fields.addAll(fields);
      for (final f in files) {
        req.files.add(await http.MultipartFile.fromPath(f.field, f.path, filename: f.filename));
      }
      final streamed = await req.send().timeout(const Duration(minutes: 3));
      return http.Response.fromStream(streamed);
    });
  }

  Future<dynamic> _send(Future<http.Response> Function() run) async {
    http.Response res;
    try {
      res = await run().timeout(const Duration(minutes: 3));
    } on SocketException {
      throw ApiException('No internet connection. Check your connection and try again.');
    } on TimeoutException {
      throw ApiException('The server took too long to answer. Please try again.');
    } on http.ClientException {
      throw ApiException('Could not reach UrbanBnB. Please try again.');
    }

    dynamic body;
    if (res.body.isNotEmpty) {
      try {
        body = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        body = null;
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    if (res.statusCode == 401) onUnauthorized?.call();

    String message = 'Something went wrong (${res.statusCode}).';
    final errors = <String, List<String>>{};
    String? code;
    if (body is Map) {
      if (body['message'] is String && (body['message'] as String).isNotEmpty) {
        message = body['message'] as String;
      }
      code = body['code']?.toString();
      final e = body['errors'];
      if (e is Map) {
        e.forEach((k, v) {
          if (v is List) errors['$k'] = v.map((x) => '$x').toList();
        });
        if (errors.isNotEmpty) message = errors.values.first.first;
      }
    }
    if (res.statusCode == 429) message = 'Too many attempts. Wait a minute and try again.';
    if (res.statusCode >= 500 && body is! Map) message = 'UrbanBnB is having a problem. Please try again shortly.';

    throw ApiException(message, status: res.statusCode, fieldErrors: errors, code: code);
  }

  static Duration get timeout => _timeout;
}

/// One page of results, whichever pagination style the endpoint uses.
class PageResult<T> {
  PageResult(this.items, {this.nextCursor, this.nextPage});
  final List<T> items;
  final String? nextCursor;
  final int? nextPage;
  bool get hasMore => nextCursor != null || nextPage != null;

  static PageResult<T> parse<T>(dynamic json, T Function(Map<String, dynamic>) fromJson) {
    final map = (json as Map).cast<String, dynamic>();
    final list = (map['data'] as List? ?? const [])
        .map((e) => fromJson((e as Map).cast<String, dynamic>()))
        .toList();
    final meta = map['meta'] is Map ? (map['meta'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final cursor = (map['next_cursor'] ?? meta['next_cursor'])?.toString();
    int? nextPage;
    final current = meta['current_page'];
    final last = meta['last_page'];
    if (current is int && last is int && current < last) nextPage = current + 1;
    return PageResult<T>(list, nextCursor: cursor, nextPage: nextPage);
  }
}
