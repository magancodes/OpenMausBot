import 'dart:convert';
import 'dart:typed_data';

class PairingInvite {
  PairingInvite({
    required this.credential,
    required this.address,
    required this.name,
    required this.endpoints,
    required this.e2e,
  });

  final String credential;
  final Uri address;
  final String? name;
  final List<CompanionEndpoint> endpoints;
  final PairingE2E? e2e;

  Uri get secureOrigin {
    final hosted = endpoints.where((endpoint) => endpoint.kind == 'hosted');
    if (hosted.isNotEmpty) return hosted.first.url;
    if (address.scheme == 'https') return address;
    throw const PairingInviteException(
      'This connection needs the encrypted phone transport. For now, use a hosted HTTPS or secure server pairing link.',
    );
  }

  static PairingInvite parse(String raw) {
    final link = Uri.tryParse(raw.trim());
    if (link == null || link.scheme != 'openmausbot' || link.host != 'pair') {
      throw const PairingInviteException(
        'Paste an OpenMausBot phone pairing link.',
      );
    }

    final credential = link.queryParameters['token'];
    if (credential == null ||
        !RegExp(r'^omb_pair_[A-Za-z0-9_-]{43}$').hasMatch(credential)) {
      throw const PairingInviteException('This pairing link is not valid.');
    }

    final address = _parseAddress(link.queryParameters['address']);
    final endpoints = _parseEndpoints(link.queryParameters['endpoints']);
    final e2e = _parseE2E(link.queryParameters['e2e']);
    final name = link.queryParameters['name']?.trim();

    return PairingInvite(
      credential: credential,
      address: address,
      name: name == null || name.isEmpty ? null : name,
      endpoints: endpoints,
      e2e: e2e,
    );
  }

  static Uri _parseAddress(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      throw const PairingInviteException('This pairing link has no address.');
    }
    final value = raw.trim();
    final candidate = Uri.tryParse(
      value.startsWith('http://') || value.startsWith('https://')
          ? value
          : 'http://$value',
    );
    if (!_validOrigin(candidate)) {
      throw const PairingInviteException(
        'This pairing link has an invalid address.',
      );
    }
    return candidate!;
  }

  static List<CompanionEndpoint> _parseEndpoints(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(utf8.decode(_decodeBase64Url(raw)));
      if (decoded is! List) throw const FormatException();
      final endpoints = <CompanionEndpoint>[];
      final seen = <String>{};
      for (final item in decoded) {
        if (item is! Map) throw const FormatException();
        final kind = item['kind'];
        final priority = item['priority'];
        final url = Uri.tryParse(item['url']?.toString() ?? '');
        if (kind is! String ||
            !const {'hosted', 'tailnet', 'lan', 'bonjour'}.contains(kind) ||
            priority is! int ||
            priority < 0 ||
            priority > 1000000 ||
            !_validOrigin(url) ||
            (kind == 'hosted') != (url!.scheme == 'https') ||
            (kind == 'tailnet' && !url.host.endsWith('.ts.net')) ||
            !seen.add(url.origin)) {
          throw const FormatException();
        }
        endpoints.add(
          CompanionEndpoint(
              url: Uri.parse(url.origin), kind: kind, priority: priority),
        );
      }
      endpoints.sort((left, right) => left.priority.compareTo(right.priority));
      return List.unmodifiable(endpoints.take(8));
    } catch (_) {
      throw const PairingInviteException(
        'This pairing link has invalid connection details.',
      );
    }
  }

  static PairingE2E? _parseE2E(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(_decodeBase64Url(raw)));
      if (decoded is! Map) throw const FormatException();
      final version = decoded['v'];
      if (version is int && version > 1) {
        throw const PairingInviteException(
          'Update OpenMausBot to connect to this computer.',
        );
      }
      final key = decoded['k'];
      final hostId = decoded['h'];
      final relays = decoded['r'];
      if (version != 1 || key is! String || !_validP256Point(key)) {
        throw const FormatException();
      }
      if ((hostId == null) != (relays == null)) throw const FormatException();
      if (hostId != null &&
          (hostId is! String ||
              !_validBytes(hostId, 16) ||
              relays is! List ||
              relays.isEmpty ||
              relays.length > 4 ||
              relays.any(
                (node) =>
                    node is! String ||
                    !RegExp(r'^relay[1-9][0-9]?\.openmausbot\.com$')
                        .hasMatch(node),
              ))) {
        throw const FormatException();
      }
      return PairingE2E(
        publicKey: key,
        hostId: hostId as String?,
        relays: relays?.cast<String>() ?? const [],
      );
    } on PairingInviteException {
      rethrow;
    } catch (_) {
      throw const PairingInviteException(
        'This pairing link has invalid encryption details.',
      );
    }
  }

  static bool _validOrigin(Uri? value) {
    return value != null &&
        (value.scheme == 'http' || value.scheme == 'https') &&
        value.host.isNotEmpty &&
        !value.host.split('.').contains('') &&
        !value.hasQuery &&
        !value.hasFragment &&
        value.userInfo.isEmpty &&
        (value.path.isEmpty || value.path == '/') &&
        (!value.hasPort || (value.port >= 1 && value.port <= 65535));
  }

  static bool _validP256Point(String value) {
    try {
      final bytes = _decodeBase64Url(value);
      return value.length == 87 && bytes.length == 65 && bytes.first == 4;
    } catch (_) {
      return false;
    }
  }

  static bool _validBytes(String value, int length) {
    try {
      return _decodeBase64Url(value).length == length;
    } catch (_) {
      return false;
    }
  }

  static Uint8List _decodeBase64Url(String value) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value)) {
      throw const FormatException();
    }
    return base64Url.decode(base64Url.normalize(value));
  }
}

class CompanionEndpoint {
  const CompanionEndpoint({
    required this.url,
    required this.kind,
    required this.priority,
  });

  final Uri url;
  final String kind;
  final int priority;
}

class PairingE2E {
  const PairingE2E({
    required this.publicKey,
    required this.hostId,
    required this.relays,
  });

  final String publicKey;
  final String? hostId;
  final List<String> relays;
}

class PairingInviteException implements Exception {
  const PairingInviteException(this.message);

  final String message;

  @override
  String toString() => message;
}
