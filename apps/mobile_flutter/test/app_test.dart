import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openmausbot_mobile/app.dart';
import 'package:openmausbot_mobile/standalone/direct_client.dart';
import 'package:openmausbot_mobile/standalone/direct_store.dart';
import 'package:openmausbot_mobile/standalone/provider_profile.dart';

void main() {
  testWidgets('starts with provider setup instead of computer pairing',
      (tester) async {
    final store = MemoryDirectStore();
    await tester.pumpWidget(
      MausBotApp(store: store, client: _FakeDirectClient()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chat with your model'), findsOneWidget);
    expect(find.byKey(const Key('api-key')), findsOneWidget);
    expect(find.text('Connect phone'), findsNothing);
    expect(find.textContaining('pairing link'), findsNothing);

    await tester.enterText(find.byKey(const Key('api-key')), 'test-key');
    await tester.tap(find.byKey(const Key('save-provider')));
    await tester.pumpAndSettle();

    expect(find.text('What do you want to know?'), findsOneWidget);
    expect(find.byKey(const Key('composer')), findsOneWidget);
    expect(store.profile?.providerId, 'xai');
  });

  testWidgets('streams a direct provider reply without a server',
      (tester) async {
    final store = MemoryDirectStore(profile: _profile);
    await tester.pumpWidget(
      MausBotApp(store: store, client: _FakeDirectClient()),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('composer')), 'Hello');
    await tester.tap(find.byKey(const Key('send')));
    await tester.pumpAndSettle();

    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Direct reply'), findsOneWidget);
    expect(store.messages.map((message) => message.text),
        containsAll(['Hello', 'Direct reply']));
  });
}

const _profile = ProviderProfile(
  providerId: 'xai',
  apiKey: 'test-key',
  baseUrl: 'https://api.x.ai/v1',
  model: 'grok-4.7',
);

class _FakeDirectClient implements DirectChatClient {
  @override
  Stream<String> streamReply(
    ProviderProfile profile,
    List<DirectMessage> messages,
  ) =>
      Stream.fromIterable(['Direct ', 'reply']);

  @override
  void cancelActive() {}

  @override
  void close() {}
}
