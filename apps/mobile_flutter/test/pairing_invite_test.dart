import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:openmausbot_mobile/connection/connection_profile.dart';
import 'package:openmausbot_mobile/connection/pairing_invite.dart';

void main() {
  const credential = 'omb_pair_AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

  test('parses a secure server invite', () {
    final invite = PairingInvite.parse(
      'openmausbot://pair?address=https%3A%2F%2Fmaus.example&token=$credential&name=Ada%27s%20Cloud',
    );

    expect(invite.credential, credential);
    expect(invite.address, Uri.parse('https://maus.example'));
    expect(invite.name, "Ada's Cloud");
    expect(invite.secureOrigin, Uri.parse('https://maus.example'));
  });

  test('prefers a hosted endpoint over a local address', () {
    final endpoints = _b64(jsonEncode([
      {'url': 'http://192.168.1.20:8810', 'kind': 'lan', 'priority': 100},
      {'url': 'https://phone.example', 'kind': 'hosted', 'priority': 0},
    ]));
    final invite = PairingInvite.parse(
      'openmausbot://pair?address=192.168.1.20%3A8810&token=$credential&endpoints=$endpoints',
    );

    expect(invite.endpoints.first.kind, 'hosted');
    expect(invite.secureOrigin, Uri.parse('https://phone.example'));
  });

  test('validates the encrypted transport descriptor', () {
    final key = _b64Bytes(Uint8List.fromList([4, ...List.filled(64, 0)]));
    final host = _b64Bytes(Uint8List(16));
    final e2e = _b64(jsonEncode({
      'v': 1,
      'k': key,
      'h': host,
      'r': ['relay1.openmausbot.com'],
    }));
    final invite = PairingInvite.parse(
      'openmausbot://pair?address=maus.local%3A8810&token=$credential&e2e=$e2e',
    );

    expect(invite.e2e?.publicKey, key);
    expect(invite.e2e?.hostId, host);
    expect(invite.e2e?.relays, ['relay1.openmausbot.com']);
  });

  test('refuses to send a device credential over plain HTTP', () {
    final invite = PairingInvite.parse(
      'openmausbot://pair?address=192.168.1.20%3A8810&token=$credential',
    );

    expect(
      () => invite.secureOrigin,
      throwsA(
        isA<PairingInviteException>().having(
          (error) => error.message,
          'message',
          contains('encrypted phone transport'),
        ),
      ),
    );
  });

  test('rejects malformed invites', () {
    for (final value in [
      '',
      'https://maus.example',
      'openmausbot://other?address=https%3A%2F%2Fmaus.example&token=$credential',
      'openmausbot://pair?address=https%3A%2F%2Fmaus.example&token=wrong',
    ]) {
      expect(() => PairingInvite.parse(value),
          throwsA(isA<PairingInviteException>()));
    }
  });

  test('connection profiles round-trip and reject insecure storage records',
      () {
    final profile = ConnectionProfile(
      origin: Uri.parse('https://maus.example'),
      token: 'omb_AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
      serverName: "Ada's Cloud",
      deviceId: 'phone-1',
    );

    expect(ConnectionProfile.decode(profile.encode())?.deviceId, 'phone-1');
    expect(
      ConnectionProfile.decode(
        profile.encode().replaceFirst('https://', 'http://'),
      ),
      isNull,
    );
  });
}

String _b64(String value) => _b64Bytes(Uint8List.fromList(utf8.encode(value)));

String _b64Bytes(Uint8List value) =>
    base64Url.encode(value).replaceAll('=', '');
