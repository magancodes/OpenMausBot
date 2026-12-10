import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'provider_profile.dart';

abstract interface class DirectChatClient {
  Stream<String> streamReply(
    ProviderProfile profile,
    List<DirectMessage> messages,
  );
  void cancelActive();
  void close();
}

class DirectChatException implements Exception {
  const DirectChatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ProviderChatClient implements DirectChatClient {
  HttpClient? _http;

  HttpClient get _client =>
      _http ??= HttpClient()..connectionTimeout = const Duration(seconds: 20);

  @override
  Stream<String> streamReply(
    ProviderProfile profile,
    List<DirectMessage> messages,
  ) async* {
    final base = Uri.tryParse(profile.baseUrl);
    if (base == null || base.scheme != 'https' || base.host.isEmpty) {
      throw const DirectChatException(
          'The API address must be a secure HTTPS URL.');
    }
    final endpoint = Uri.parse(
      '${profile.baseUrl.replaceFirst(RegExp(r'/+$'), '')}/'
      '${profile.protocol == ProviderProtocol.anthropic ? 'messages' : 'chat/completions'}',
    );
    try {
      final request = await _client.postUrl(endpoint);
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      if (profile.protocol == ProviderProtocol.anthropic) {
        request.headers.set('x-api-key', profile.apiKey);
        request.headers.set('anthropic-version', '2023-06-01');
      } else {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${profile.apiKey}',
        );
      }
      request.write(jsonEncode(providerRequestBody(profile, messages)));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = await _readError(response);
        throw DirectChatException(
          message.isEmpty
              ? 'The provider returned HTTP ${response.statusCode}.'
              : message,
        );
      }
      await for (final line
          in response.transform(utf8.decoder).transform(const LineSplitter())) {
        if (!line.startsWith('data:')) continue;
        final data = line.substring(5).trim();
        if (data.isEmpty || data == '[DONE]') continue;
        final delta = parseProviderDelta(profile.protocol, data);
        if (delta.isNotEmpty) yield delta;
      }
    } on DirectChatException {
      rethrow;
    } on SocketException catch (error) {
      throw DirectChatException(
        error.message.isEmpty ? 'Could not reach the provider.' : error.message,
      );
    } on HandshakeException {
      throw const DirectChatException(
          'The provider failed the secure connection.');
    } on FormatException {
      throw const DirectChatException(
          'The provider returned an unreadable response.');
    }
  }

  Future<String> _readError(HttpClientResponse response) async {
    final buffer = StringBuffer();
    var length = 0;
    await for (final chunk in response.transform(utf8.decoder)) {
      length += chunk.length;
      if (length > 1024 * 1024) break;
      buffer.write(chunk);
    }
    final body = buffer.toString();
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final error = json['error'];
      if (error is Map<String, dynamic>) {
        return error['message'] as String? ?? body;
      }
      return json['message'] as String? ?? body;
    } on FormatException {
      return body;
    }
  }

  @override
  void cancelActive() {
    _http?.close(force: true);
    _http = null;
  }

  @override
  void close() => cancelActive();
}

Map<String, Object> providerRequestBody(
  ProviderProfile profile,
  List<DirectMessage> messages,
) {
  final rows = messages
      .map((message) => {
            'role': message.role == 'assistant' ? 'assistant' : 'user',
            'content': message.text,
          })
      .toList();
  if (profile.protocol == ProviderProtocol.anthropic) {
    return {
      'model': profile.model,
      'max_tokens': 4096,
      'stream': true,
      'messages': rows,
    };
  }
  return {
    'model': profile.model,
    'stream': true,
    'messages': rows,
  };
}

String parseProviderDelta(ProviderProtocol protocol, String data) {
  final json = jsonDecode(data) as Map<String, dynamic>;
  if (protocol == ProviderProtocol.anthropic) {
    if (json['type'] != 'content_block_delta') return '';
    final delta = json['delta'];
    return delta is Map<String, dynamic> ? delta['text'] as String? ?? '' : '';
  }
  final choices = json['choices'];
  if (choices is! List || choices.isEmpty) return '';
  final choice = choices.first;
  if (choice is! Map<String, dynamic>) return '';
  final delta = choice['delta'];
  return delta is Map<String, dynamic> ? delta['content'] as String? ?? '' : '';
}
