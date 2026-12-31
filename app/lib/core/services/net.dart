import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class NetEntry {
  const NetEntry(this.at, this.host, this.why, this.result);
  final DateTime at;
  final String host, why, result;
}

class NetException implements Exception {
  const NetException(this.message);

  /// Written for people.
  final String message;
  @override
  String toString() => message;
}

final netProvider = NotifierProvider<NetGate, List<NetEntry>>(NetGate.new);

/// The only door to the internet. Unknown hosts are refused, and every
/// request is listed in Settings. Simulated apps must not import this file;
/// a test checks that.
class NetGate extends Notifier<List<NetEntry>> {
  static const hosts = {
    'api.open-meteo.com': 'Weather',
    'api.pwnedpasswords.com': 'Leaked-password check',
    'api.audd.io': 'Song recognition',
  };

  /// Servers the user typed in themselves, such as Home Assistant.
  final _own = <String>{};

  /// Replaced in tests.
  @visibleForTesting
  HttpClient Function() client = HttpClient.new;

  @override
  List<NetEntry> build() => const [];

  void allowOwn(String host) => _own.add(host);

  bool allowed(Uri u) => (hosts.containsKey(u.host) && u.scheme == 'https') || _own.contains(u.host);

  void _note(Uri u, String why, String result) =>
      state = [NetEntry(DateTime.now(), u.host, why, result), ...state.take(99)];

  /// For sockets that this class does not carry itself.
  void check(Uri u, String why) {
    if (!allowed(u)) {
      _note(u, why, 'refused');
      throw NetException('${u.host} is not on the allowed list');
    }
    _note(u, why, 'opened');
  }

  Future<String> send(
    Uri u, {
    required String why,
    String method = 'GET',
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    if (!allowed(u)) {
      _note(u, why, 'refused');
      throw NetException('${u.host} is not on the allowed list');
    }
    final c = client()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await c.openUrl(method, u);
      headers.forEach(req.headers.set);
      req.headers.set(HttpHeaders.userAgentHeader, 'app');
      if (body != null) req.add(body);
      final res = await req.close().timeout(const Duration(seconds: 15));
      final text = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 15));
      _note(u, why, '${res.statusCode}');
      if (res.statusCode >= 400) throw NetException('The service answered ${res.statusCode}');
      return text;
    } on NetException {
      rethrow;
    } on TimeoutException {
      _note(u, why, 'timed out');
      throw const NetException('The service took too long to answer');
    } on Object {
      _note(u, why, 'no connection');
      throw const NetException('No connection');
    } finally {
      c.close(force: true);
    }
  }
}
