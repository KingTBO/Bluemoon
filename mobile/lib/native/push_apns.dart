// 轻伴's Cheer notifications (0.178.0): Apple's push service directly, no Firebase (Tengbo, 2026-12-09: "yes please do").
// The iPhone gives the app its device token (ios/Runner/AppDelegate.swift, ApnsBridge, channel app.fasting/apns); Push
// saves it on our China server (save_push_token, like Bluemoon's), and the server signs each Cheer with the team's push
// key and sends it to Apple itself (supabase/china/install.sh, helper /cheer-push). Apple's push service is part of
// iOS, not an SDK, so nothing is added to the filing's SDK list.
import 'dart:async';

import 'package:flutter/services.dart';

import 'push_port.dart';

class ApnsPort implements PushPort {
  ApnsPort({MethodChannel? channel}) : _ch = channel ?? const MethodChannel('app.fasting/apns');

  final MethodChannel _ch;
  final _tokens = StreamController<String>.broadcast();
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  final _opens = StreamController<Map<String, dynamic>>.broadcast();
  String? _token;

  static Map<String, dynamic> _map(Object? a) =>
      a is Map ? {for (final e in a.entries) '${e.key}': e.value} : <String, dynamic>{};

  @override
  Future<void> init() async {
    _ch.setMethodCallHandler((c) async {
      switch (c.method) {
        case 'token': // Apple gave (or changed) this phone's token
          final t = '${c.arguments ?? ''}';
          if (t.isNotEmpty) {
            _token = t;
            _tokens.add(t);
          }
        case 'message': // arrived while the app is open: nothing shows, Friends reads the group again
          _messages.add(_map(c.arguments));
        case 'open': // the person tapped it
          _opens.add(_map(c.arguments));
      }
      return null;
    });
    await _ch.invokeMethod<void>('init');
  }

  @override
  Future<String> permission() async => await _ch.invokeMethod<String>('permission') ?? 'unknown';

  @override
  Future<String> ask() async => await _ch.invokeMethod<String>('ask') ?? 'unknown';

  @override
  Future<String?> token() async {
    // Apple answers the registration within a moment of the permission
    for (var n = 0; n < 10 && _token == null; n++) {
      final t = await _ch.invokeMethod<String>('token');
      if (t != null && t.isNotEmpty) return _token = t;
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return _token;
  }

  @override
  Stream<String> get onToken => _tokens.stream;

  @override
  Stream<Map<String, dynamic>> get onMessage => _messages.stream;

  @override
  Stream<Map<String, dynamic>> get onOpen => _opens.stream;

  @override
  Future<Map<String, dynamic>?> initial() async {
    final m = await _ch.invokeMethod<Object?>('initial');
    return m == null ? null : _map(m);
  }
}
