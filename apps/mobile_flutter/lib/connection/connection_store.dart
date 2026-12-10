import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'connection_profile.dart';

abstract interface class ConnectionStore {
  Future<ConnectionProfile?> read();
  Future<void> write(ConnectionProfile profile);
  Future<void> clear();
}

class SecureConnectionStore implements ConnectionStore {
  SecureConnectionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'openmausbot.connection.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<ConnectionProfile?> read() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : ConnectionProfile.decode(value);
  }

  @override
  Future<void> write(ConnectionProfile profile) {
    return _storage.write(key: _key, value: profile.encode());
  }

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class MemoryConnectionStore implements ConnectionStore {
  MemoryConnectionStore([this.value]);

  ConnectionProfile? value;

  @override
  Future<ConnectionProfile?> read() async => value;

  @override
  Future<void> write(ConnectionProfile profile) async => value = profile;

  @override
  Future<void> clear() async => value = null;
}
