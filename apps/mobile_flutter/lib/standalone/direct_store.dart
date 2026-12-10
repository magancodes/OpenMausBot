import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'provider_profile.dart';

abstract interface class DirectStore {
  Future<ProviderProfile?> readProfile();
  Future<void> writeProfile(ProviderProfile profile);
  Future<void> clearProfile();
  Future<List<DirectMessage>> readMessages();
  Future<void> writeMessages(List<DirectMessage> messages);
  Future<void> clearMessages();
}

class SecureDirectStore implements DirectStore {
  SecureDirectStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _profileKey = 'openmausbot.direct.profile.v1';
  static const _messagesKey = 'openmausbot.direct.messages.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<ProviderProfile?> readProfile() async {
    final value = await _storage.read(key: _profileKey);
    return value == null ? null : ProviderProfile.decode(value);
  }

  @override
  Future<void> writeProfile(ProviderProfile profile) =>
      _storage.write(key: _profileKey, value: profile.encode());

  @override
  Future<void> clearProfile() => _storage.delete(key: _profileKey);

  @override
  Future<List<DirectMessage>> readMessages() async {
    final value = await _storage.read(key: _messagesKey);
    if (value == null) return [];
    final rows = jsonDecode(value) as List<dynamic>;
    return rows
        .map((row) => DirectMessage.fromJson(row as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<void> writeMessages(List<DirectMessage> messages) {
    final bounded = messages.length <= 100
        ? List<DirectMessage>.of(messages)
        : messages.sublist(messages.length - 100);
    var encoded = jsonEncode(
      bounded.map((message) => message.toJson()).toList(),
    );
    while (encoded.length > 512 * 1024 && bounded.length > 1) {
      bounded.removeAt(0);
      encoded = jsonEncode(
        bounded.map((message) => message.toJson()).toList(),
      );
    }
    return _storage.write(
      key: _messagesKey,
      value: encoded,
    );
  }

  @override
  Future<void> clearMessages() => _storage.delete(key: _messagesKey);
}

class MemoryDirectStore implements DirectStore {
  MemoryDirectStore({this.profile, List<DirectMessage>? messages})
      : messages = messages ?? [];

  ProviderProfile? profile;
  List<DirectMessage> messages;

  @override
  Future<ProviderProfile?> readProfile() async => profile;

  @override
  Future<void> writeProfile(ProviderProfile value) async => profile = value;

  @override
  Future<void> clearProfile() async => profile = null;

  @override
  Future<List<DirectMessage>> readMessages() async => List.of(messages);

  @override
  Future<void> writeMessages(List<DirectMessage> value) async =>
      messages = List.of(value);

  @override
  Future<void> clearMessages() async => messages = [];
}
