import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

/// Error shown to the user (message comes from the server when it sends one).
class ApiException implements Exception {
  ApiException(this.message, {this.status, this.code});

  final String message;
  final int? status;
  final String? code;

  @override
  String toString() => message;
}

/// Thin JSON client for the restaurant API. Money always arrives as strings.
class Api {
  Api({http.Client? client, this.base = apiBase})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String base;
  String? token;

  /// Chain outlet to work in (sent as X-Outlet-Id). Null = the login's own.
  int? outletId;

  /// Called when the server says the token is no longer valid.
  void Function()? onUnauthorized;

  /// Called when the server refuses the chosen chain outlet.
  void Function()? onOutletRejected;

  /// Called when the admin has switched off the feature a call belongs to.
  void Function()? onFeatureOff;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
    if (outletId != null) 'X-Outlet-Id': '$outletId',
  };

  Future<dynamic> get(String path, [Map<String, String>? query]) =>
      _send('GET', path, query: query);

  Future<dynamic> post(String path, [Object? body]) =>
      _send('POST', path, body: body);

  Future<dynamic> patch(String path, [Object? body]) =>
      _send('PATCH', path, body: body);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final uri = Uri.parse('$base$path').replace(queryParameters: query);
    final req = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    http.Response res;
    try {
      final streamed = await _client
          .send(req)
          .timeout(const Duration(seconds: 25));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('The server is taking too long. Please try again.');
    } catch (_) {
      throw ApiException('No internet connection. Please check and try again.');
    }
    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {
      data = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    if (res.statusCode == 401) onUnauthorized?.call();
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    if (res.statusCode == 403 &&
        map['code'] == 'OUTLET_NOT_ALLOWED' &&
        outletId != null) {
      onOutletRejected?.call();
    }
    if (res.statusCode == 403 && map['code'] == 'FEATURE_OFF') {
      onFeatureOff?.call();
    }
    var message =
        (map['message'] as String?) ??
        'Something went wrong (${res.statusCode}).';
    final errors = map['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) message = first.first.toString();
    }
    throw ApiException(
      message,
      status: res.statusCode,
      code: map['code'] as String?,
    );
  }
}
