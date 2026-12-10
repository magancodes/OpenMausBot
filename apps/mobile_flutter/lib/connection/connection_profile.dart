import 'dart:convert';

class ConnectionProfile {
  const ConnectionProfile({
    required this.origin,
    required this.token,
    required this.serverName,
    this.deviceId,
  });

  final Uri origin;
  final String token;
  final String serverName;
  final String? deviceId;

  String encode() => jsonEncode({
        'origin': origin.toString(),
        'token': token,
        'serverName': serverName,
        if (deviceId != null) 'deviceId': deviceId,
      });

  static ConnectionProfile? decode(String raw) {
    try {
      final value = jsonDecode(raw);
      if (value is! Map) return null;
      final origin = Uri.tryParse(value['origin']?.toString() ?? '');
      final token = value['token'];
      final serverName = value['serverName'];
      final deviceId = value['deviceId'];
      if (origin == null ||
          origin.scheme != 'https' ||
          origin.host.isEmpty ||
          token is! String ||
          !RegExp(r'^omb_[A-Za-z0-9_-]{16,}$').hasMatch(token) ||
          serverName is! String ||
          serverName.isEmpty ||
          (deviceId != null && deviceId is! String)) {
        return null;
      }
      return ConnectionProfile(
        origin: origin,
        token: token,
        serverName: serverName,
        deviceId: deviceId as String?,
      );
    } catch (_) {
      return null;
    }
  }
}
