import 'dart:async';

import 'package:flutter/services.dart';

abstract interface class LinkSource {
  Future<Uri?> initialLink();
  Stream<Uri> get links;
  void dispose();
}

class AndroidLinkSource implements LinkSource {
  AndroidLinkSource() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'link' || call.arguments is! String) return;
      final link = Uri.tryParse(call.arguments as String);
      if (link != null) _links.add(link);
    });
  }

  static const _channel = MethodChannel('com.openmausbot.mobile/links');
  final _links = StreamController<Uri>.broadcast();

  @override
  Stream<Uri> get links => _links.stream;

  @override
  Future<Uri?> initialLink() async {
    final raw = await _channel.invokeMethod<String>('initialLink');
    return raw == null ? null : Uri.tryParse(raw);
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    _links.close();
  }
}

class MemoryLinkSource implements LinkSource {
  MemoryLinkSource({this.initial});

  final Uri? initial;
  final controller = StreamController<Uri>.broadcast();

  @override
  Stream<Uri> get links => controller.stream;

  @override
  Future<Uri?> initialLink() async => initial;

  @override
  void dispose() => controller.close();
}
