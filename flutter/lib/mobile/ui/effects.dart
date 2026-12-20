import 'dart:convert';
import 'package:flutter/material.dart';

class RdEffects extends ChangeNotifier {
  static final instance = RdEffects();
  Map<String, dynamic> _options = {};
  Future<void> Function(String)? _write;
  Future<void> _pending = Future.value();
  void configure(String raw, Future<void> Function(String) write) {
    _write = write;
    try {
      final data = jsonDecode(raw.isEmpty ? '{}' : raw);
      if (data is Map<String, dynamic>) _options = data;
    } on FormatException {
      _options = {};
    }
  }

  Object? option(String key) => _options[key];
  bool enabled(String key) => _options[key] != false;
  String get level =>
      const ['lite', 'normal', 'full'].contains(_options['level'])
          ? _options['level']
          : 'normal';
  bool get off =>
      !enabled('motion') ||
      enabled('system') &&
          WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
              .disableAnimations;
  Duration time(int ms) => off
      ? Duration.zero
      : Duration(
          milliseconds: switch (level) {
          'lite' => (ms * .55).round().clamp(1, 110),
          'full' => (ms * 1.24).round(),
          _ => ms
        });
  AnimationStyle get animation =>
      AnimationStyle(duration: time(200), reverseDuration: time(160));
  String mode(String id) =>
      _options[id] is bool ? (_options[id] ? 'on' : 'off') : 'auto';
  bool frame(String id, {bool legacy = true}) =>
      _options[id] is bool ? _options[id] : enabled('frames') && legacy;
  void set(String key, dynamic value) {
    if (value == null) {
      _options.remove(key);
    } else {
      _options[key] = value;
    }
    final raw = jsonEncode(_options);
    _pending = _pending.then((_) async {
      await _write?.call(raw);
    }).catchError((Object e, StackTrace stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
    });
    notifyListeners();
  }
}

final rdEffects = RdEffects.instance;
