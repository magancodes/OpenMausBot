import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openmausbot_mobile/app.dart';
import 'package:openmausbot_mobile/connection/connection_store.dart';
import 'package:openmausbot_mobile/connection/link_source.dart';
import 'package:openmausbot_mobile/network/companion_client.dart';

void main() {
  testWidgets('shows the phone connection flow', (tester) async {
    final links = MemoryLinkSource();
    final client = CompanionClient();
    await tester.pumpWidget(
      MausBotApp(
        connectionStore: MemoryConnectionStore(),
        linkSource: links,
        companionClient: client,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your AI team, wherever you are'), findsOneWidget);
    expect(find.byKey(const Key('pairing-link')), findsOneWidget);
    expect(find.text('Connect phone'), findsOneWidget);

    await tester.tap(find.byKey(const Key('connect')));
    await tester.pump();

    expect(find.byKey(const Key('pairing-error')), findsOneWidget);
    expect(
        find.text('Paste an OpenMausBot phone pairing link.'), findsOneWidget);
  });

  testWidgets('previews an Android deep link before connecting',
      (tester) async {
    const token = 'omb_pair_AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
    final links = MemoryLinkSource(
      initial: Uri.parse(
        'openmausbot://pair?address=https%3A%2F%2Fmaus.example&token=$token&name=My%20Cloud',
      ),
    );
    await tester.pumpWidget(
      MausBotApp(
        connectionStore: MemoryConnectionStore(),
        linkSource: links,
        companionClient: CompanionClient(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Cloud'), findsOneWidget);
    expect(find.text('Direct connection'), findsOneWidget);
  });
}
