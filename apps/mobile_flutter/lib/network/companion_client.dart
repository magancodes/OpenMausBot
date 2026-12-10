import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../connection/connection_profile.dart';
import '../connection/pairing_invite.dart';
import '../models/mobile_models.dart';

class CompanionClient {
  CompanionClient({HttpClient? httpClient})
      : _httpClient = httpClient ?? HttpClient() {
    _httpClient.connectionTimeout = const Duration(seconds: 15);
  }

  final HttpClient _httpClient;

  Future<ConnectionProfile> pair(PairingInvite invite) async {
    final origin = invite.secureOrigin;
    final response = await _jsonRequest(
      'POST',
      origin.replace(path: '/api/pair', query: null),
      body: {
        'credential': invite.credential,
        'deviceName': 'Android phone',
        'platform': 'android',
        'pairRequestId': requestId(),
      },
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw CompanionException(_errorMessage(response.body));
    }
    final body = response.body;
    final token = body['token'];
    final serverName = body['serverName'];
    final device = body['device'];
    if (token is! String ||
        !RegExp(r'^omb_[A-Za-z0-9_-]{16,}$').hasMatch(token) ||
        serverName is! String ||
        serverName.isEmpty ||
        (device != null && device is! Map)) {
      throw const CompanionException(
        'The computer returned an invalid pairing response.',
      );
    }
    final deviceId =
        device is Map && device['id'] is String ? device['id'] as String : null;
    return ConnectionProfile(
      origin: _secureResponseOrigin(body, origin),
      token: token,
      serverName: serverName,
      deviceId: deviceId,
    );
  }

  Future<List<BotSummary>> bots(
    ConnectionProfile profile, {
    int messages = 20,
  }) async {
    final body = await _get(
      profile,
      '/api/bots',
      query: {'messages': '$messages', 'threads': 'page'},
    );
    final records = body['bots'];
    if (records is! List) {
      throw const CompanionException('The bot list could not be read.');
    }
    return records
        .whereType<Map>()
        .map(BotSummary.fromJson)
        .whereType<BotSummary>()
        .toList(growable: false);
  }

  Future<BotSummary> bot(ConnectionProfile profile, String botId) async {
    final listing = await bots(profile, messages: 200);
    return listing.firstWhere(
      (bot) => bot.id == botId,
      orElse: () => throw const CompanionException('This bot is unavailable.'),
    );
  }

  Future<BotSummary> createBot(
    ConnectionProfile profile,
    String name,
  ) async {
    final body = await _write(
      profile,
      'POST',
      '/api/bots',
      body: {'name': name.trim()},
      accepted: const {200, 201},
    );
    final record = body['bot'];
    final bot = record is Map ? BotSummary.fromJson(record) : null;
    if (bot == null) {
      throw const CompanionException('The new bot could not be read.');
    }
    return bot;
  }

  Future<BotSummary> createThread(
    ConnectionProfile profile,
    String botId,
  ) async {
    final body = await _write(
      profile,
      'POST',
      '/api/bots/${Uri.encodeComponent(botId)}/tasks',
      body: const {},
      accepted: const {200, 201},
    );
    final record = body['bot'];
    final bot = record is Map ? BotSummary.fromJson(record) : null;
    if (bot == null) {
      throw const CompanionException('The conversation could not be created.');
    }
    return bot;
  }

  Future<BotSummary> openThread(
    ConnectionProfile profile,
    String botId,
    String threadId,
  ) async {
    final body = await _write(
      profile,
      'POST',
      '/api/bots/${Uri.encodeComponent(botId)}/tasks/${Uri.encodeComponent(threadId)}',
      query: const {'messages': '200'},
      body: const {},
    );
    final record = body['bot'];
    final bot = record is Map ? BotSummary.fromJson(record) : null;
    if (bot == null) {
      throw const CompanionException('The conversation could not be opened.');
    }
    return bot;
  }

  Future<Map<String, Object?>> sendMessage(
    ConnectionProfile profile, {
    required String botId,
    required String threadId,
    required String text,
    required String sendId,
  }) {
    return _write(
      profile,
      'POST',
      '/api/bots/${Uri.encodeComponent(botId)}/messages',
      body: {
        'text': text,
        'threadId': threadId,
        'sendId': sendId,
      },
      accepted: const {200, 201, 202},
    );
  }

  Future<void> interrupt(
    ConnectionProfile profile,
    String botId,
    String threadId,
  ) async {
    await _write(
      profile,
      'POST',
      '/api/bots/${Uri.encodeComponent(botId)}/interrupt',
      body: {'threadId': threadId},
    );
  }

  Future<void> markRead(
    ConnectionProfile profile,
    String botId,
    String threadId,
  ) async {
    await _write(
      profile,
      'POST',
      '/api/bots/${Uri.encodeComponent(botId)}/read',
      body: {'threadId': threadId, 'reason': 'seen'},
    );
  }

  Stream<Map<String, Object?>> events(ConnectionProfile profile) async* {
    try {
      final request = await _httpClient.getUrl(
        _uri(profile, '/api/events', query: const {'screens': 'off'}),
      );
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${profile.token}',
      );
      final response = await request.close();
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const CompanionException(
          'This phone no longer has access. Connect it again.',
        );
      }
      if (response.statusCode != 200) {
        throw const CompanionException('Live updates are unavailable.');
      }
      final lines =
          response.transform(utf8.decoder).transform(const LineSplitter());
      final data = <String>[];
      await for (final line in lines) {
        if (line.isEmpty) {
          final frame = _decodeFrame(data);
          data.clear();
          if (frame != null) yield frame;
        } else if (line.startsWith('data:')) {
          data.add(line.startsWith('data: ')
              ? line.substring(6)
              : line.substring(5));
        }
      }
    } on CompanionException {
      rethrow;
    } on SocketException {
      throw const CompanionException('Live updates lost their connection.');
    } on HandshakeException {
      throw const CompanionException(
        'Could not verify this computer’s secure connection.',
      );
    }
  }

  Future<Map<String, Object?>> config(ConnectionProfile profile) =>
      _get(profile, '/api/config');

  Future<Map<String, Object?>> saveProviderKey(
    ConnectionProfile profile,
    ProviderSpec provider,
    String key, {
    required bool firstKey,
  }) {
    return _write(
      profile,
      'PUT',
      '/api/config',
      body: provider.patch(key.trim(), firstKey: firstKey),
    );
  }

  Future<String> testProviderKey(
    ConnectionProfile profile,
    ProviderSpec provider,
  ) async {
    if (!provider.testable) return 'Saved';
    final result = await _write(
      profile,
      'POST',
      '/api/keys/test',
      body: {'provider': provider.id},
    );
    if (result['ok'] != true) {
      final reason = result['reason'];
      throw CompanionException(switch (reason) {
        'rejected' => 'The provider rejected this key.',
        'unreachable' => 'The provider could not be reached.',
        _ => 'The key could not be verified.',
      });
    }
    final models = result['models'];
    if (models is List && models.isNotEmpty) {
      return 'Connected · ${models.take(2).join(', ')}';
    }
    return 'Connected';
  }

  Future<List<RoutineSummary>> routines(ConnectionProfile profile) async {
    final body = await _get(profile, '/api/routines');
    final records = body['routines'];
    if (records is! List) return const [];
    return records
        .whereType<Map>()
        .map(RoutineSummary.fromJson)
        .whereType<RoutineSummary>()
        .toList(growable: false);
  }

  Future<RoutineSummary> createRoutine(
    ConnectionProfile profile, {
    required String botId,
    required String name,
    required String prompt,
    required int everyMinutes,
  }) async {
    final body = await _write(
      profile,
      'POST',
      '/api/routines',
      body: {
        'name': name.trim(),
        'prompt': prompt.trim(),
        'botId': botId,
        'enabled': true,
        'schedule': {
          'type': 'interval',
          'everyMinutes': everyMinutes,
          'anchorAt': DateTime.now().millisecondsSinceEpoch + 60000,
        },
      },
      accepted: const {200, 201},
    );
    final routine = body['routine'];
    final parsed = routine is Map ? RoutineSummary.fromJson(routine) : null;
    if (parsed == null) {
      throw const CompanionException('The automation could not be read.');
    }
    return parsed;
  }

  Future<RoutineSummary> setRoutineEnabled(
    ConnectionProfile profile,
    RoutineSummary routine,
    bool enabled,
  ) async {
    final body = await _write(
      profile,
      'PATCH',
      '/api/routines/${Uri.encodeComponent(routine.id)}',
      body: {'enabled': enabled},
    );
    final record = body['routine'];
    return record is Map
        ? RoutineSummary.fromJson(record) ?? routine.copyWith(enabled: enabled)
        : routine.copyWith(enabled: enabled);
  }

  Future<void> runRoutine(
    ConnectionProfile profile,
    String routineId,
  ) async {
    await _write(
      profile,
      'POST',
      '/api/routines/${Uri.encodeComponent(routineId)}/run',
      accepted: const {200, 201, 202},
    );
  }

  Future<void> deleteRoutine(
    ConnectionProfile profile,
    String routineId,
  ) async {
    await _write(
      profile,
      'DELETE',
      '/api/routines/${Uri.encodeComponent(routineId)}',
    );
  }

  Future<List<AppConnector>> connectors(ConnectionProfile profile) async {
    final answers = await Future.wait([
      _get(profile, '/api/connectors/catalog'),
      _get(profile, '/api/connectors/connected'),
    ]);
    final cards = answers[0]['cards'];
    final services = answers[1]['services'];
    if (cards is! List) return const [];
    final status = services is Map ? services : const {};
    return cards
        .whereType<Map>()
        .map((card) {
          final slug = card['slug']?.toString() ?? '';
          final service = status[slug];
          final record = service is Map ? service : const {};
          final accounts = record['accounts'];
          final parsedAccounts = accounts is List
              ? accounts
                  .whereType<Map>()
                  .map((account) {
                    final id = account['id']?.toString() ?? '';
                    final alias = account['alias']?.toString();
                    return ConnectorAccount(
                      id: id,
                      label: alias == null || alias.isEmpty ? 'Account' : alias,
                    );
                  })
                  .where((account) => account.id.isNotEmpty)
                  .toList(growable: false)
              : const <ConnectorAccount>[];
          final activeAccount = accounts is List &&
              accounts.whereType<Map>().any(
                    (account) =>
                        account['status']?.toString().toLowerCase() == 'active',
                  );
          return AppConnector(
            slug: slug,
            label: card['label']?.toString() ?? slug,
            blurb: card['blurb']?.toString() ?? '',
            connected: activeAccount || record['connected'] == true,
            pending: record['pending'] == true,
            accounts: parsedAccounts,
          );
        })
        .where((connector) => connector.slug.isNotEmpty)
        .toList(growable: false);
  }

  Future<Uri> authorizeConnector(
    ConnectionProfile profile,
    String slug,
  ) async {
    final body = await _write(
      profile,
      'POST',
      '/api/connectors/${Uri.encodeComponent(slug)}/authorize',
    );
    final url = Uri.tryParse(body['url']?.toString() ?? '');
    if (url == null || url.scheme != 'https' || url.host.isEmpty) {
      throw const CompanionException(
        'The app returned an invalid sign-in address.',
      );
    }
    return url;
  }

  Future<void> disconnectConnector(
    ConnectionProfile profile,
    String slug,
    String accountId,
  ) async {
    await _write(
      profile,
      'DELETE',
      '/api/connectors/${Uri.encodeComponent(slug)}/accounts/${Uri.encodeComponent(accountId)}',
    );
  }

  Future<List<ComputerRow>> computers(ConnectionProfile profile) async {
    final body = await _get(profile, '/api/computers/bots');
    final rows = body['rows'];
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map(ComputerRow.fromJson)
        .whereType<ComputerRow>()
        .toList(growable: false);
  }

  void close() => _httpClient.close(force: true);

  Future<Map<String, Object?>> _get(
    ConnectionProfile profile,
    String path, {
    Map<String, String>? query,
  }) async {
    final response = await _jsonRequest(
      'GET',
      _uri(profile, path, query: query),
      token: profile.token,
    );
    _requireSuccess(response);
    return response.body;
  }

  Future<Map<String, Object?>> _write(
    ConnectionProfile profile,
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    Set<int> accepted = const {200},
  }) async {
    final response = await _jsonRequest(
      method,
      _uri(profile, path, query: query),
      body: body,
      token: profile.token,
    );
    _requireSuccess(response, accepted: accepted);
    return response.body;
  }

  void _requireSuccess(
    _JsonResponse response, {
    Set<int> accepted = const {200},
  }) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const CompanionException(
        'This phone no longer has access. Connect it again.',
      );
    }
    if (!accepted.contains(response.statusCode)) {
      throw CompanionException(_errorMessage(response.body));
    }
  }

  Future<_JsonResponse> _jsonRequest(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    String? token,
  }) async {
    try {
      final request = await _httpClient.openUrl(method, uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close();
      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length > 4 * 1024 * 1024) {
          throw const CompanionException(
            'The computer returned too much data.',
          );
        }
      }
      final decoded =
          bytes.isEmpty ? <String, Object?>{} : jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) {
        throw const CompanionException(
          'The computer returned an invalid response.',
        );
      }
      return _JsonResponse(
        statusCode: response.statusCode,
        body: Map<String, Object?>.from(decoded),
      );
    } on CompanionException {
      rethrow;
    } on SocketException {
      throw const CompanionException(
        'Could not reach this computer. Check its connection and try again.',
      );
    } on HandshakeException {
      throw const CompanionException(
        'Could not verify this computer’s secure connection.',
      );
    } on FormatException {
      throw const CompanionException(
        'The computer returned an invalid response.',
      );
    }
  }

  static Uri _uri(
    ConnectionProfile profile,
    String path, {
    Map<String, String>? query,
  }) {
    return profile.origin.replace(
      path: path,
      queryParameters: query?.isEmpty == true ? null : query,
    );
  }

  static Map<String, Object?>? _decodeFrame(List<String> data) {
    if (data.isEmpty) return null;
    try {
      final value = jsonDecode(data.join('\n'));
      return value is Map ? Map<String, Object?>.from(value) : null;
    } on FormatException {
      return null;
    }
  }

  static Uri _secureResponseOrigin(Map<String, Object?> body, Uri fallback) {
    final endpoints = body['endpoints'];
    if (endpoints is List) {
      for (final endpoint in endpoints.whereType<Map>()) {
        if (endpoint['kind'] != 'hosted') continue;
        final url = Uri.tryParse(endpoint['url']?.toString() ?? '');
        if (url != null &&
            url.scheme == 'https' &&
            url.host.isNotEmpty &&
            (url.path.isEmpty || url.path == '/') &&
            !url.hasQuery &&
            !url.hasFragment &&
            url.userInfo.isEmpty) {
          return Uri.parse(url.origin);
        }
      }
    }
    return fallback;
  }

  static String _errorMessage(Map<String, Object?> body) {
    final message = body['error'];
    return message is String && message.trim().isNotEmpty
        ? message
        : 'The computer could not complete this request.';
  }

  static String requestId() {
    final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}

class CompanionException implements Exception {
  const CompanionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _JsonResponse {
  const _JsonResponse({required this.statusCode, required this.body});

  final int statusCode;
  final Map<String, Object?> body;
}
