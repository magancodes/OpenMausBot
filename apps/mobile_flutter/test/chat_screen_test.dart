import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openmausbot_mobile/chat/chat_screen.dart';
import 'package:openmausbot_mobile/connection/connection_profile.dart';
import 'package:openmausbot_mobile/models/mobile_models.dart';
import 'package:openmausbot_mobile/network/companion_client.dart';

void main() {
  testWidgets('sends a message and paints a streamed bot reply',
      (tester) async {
    final client = _ChatClient();
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(
          profile: _profile,
          client: client,
          initialBot: _bot,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('chat-composer')), 'Hello');
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();

    expect(client.sent, ['Hello']);
    expect(find.text('Hello'), findsOneWidget);

    client.frames.add({
      'kind': 'runtime',
      'event': {
        'type': 'content.delta',
        'threadId': 'thread-1',
        'streamKind': 'assistant_text',
        'itemId': 'reply-1',
        'delta': 'Hi ',
      },
    });
    client.frames.add({
      'kind': 'runtime',
      'event': {
        'type': 'content.delta',
        'threadId': 'thread-1',
        'streamKind': 'assistant_text',
        'itemId': 'reply-1',
        'delta': 'there',
      },
    });
    await tester.pump();

    expect(find.text('Hi there'), findsOneWidget);

    client.frames.add({
      'kind': 'runtime',
      'event': {
        'type': 'turn.completed',
        'threadId': 'thread-1',
        'ok': true,
      },
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Send'), findsOneWidget);

    await client.frames.close();
    client.close();
  });
}

final _profile = ConnectionProfile(
  origin: Uri.parse('https://maus.example'),
  token: 'omb_AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
  serverName: 'Test cloud',
);

const _bot = BotSummary(
  id: 'scout',
  threadId: 'thread-1',
  name: 'Scout',
  title: '',
  description: '',
  color: 'green',
  unread: false,
  busy: false,
  messages: [],
  tasks: [
    BotThread(
      id: 'thread-1',
      title: 'Main',
      createdAt: 1,
      unread: false,
    ),
  ],
);

class _ChatClient extends CompanionClient {
  final frames = StreamController<Map<String, Object?>>();
  final sent = <String>[];

  @override
  Future<BotSummary> bot(ConnectionProfile profile, String botId) async => _bot;

  @override
  Stream<Map<String, Object?>> events(ConnectionProfile profile) =>
      frames.stream;

  @override
  Future<void> markRead(
    ConnectionProfile profile,
    String botId,
    String threadId,
  ) async {}

  @override
  Future<Map<String, Object?>> sendMessage(
    ConnectionProfile profile, {
    required String botId,
    required String threadId,
    required String text,
    required String sendId,
  }) async {
    sent.add(text);
    return {};
  }
}
