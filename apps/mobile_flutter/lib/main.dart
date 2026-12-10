import 'package:flutter/material.dart';

import 'app.dart';
import 'connection/connection_store.dart';
import 'connection/link_source.dart';
import 'network/companion_client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MausBotApp(
      connectionStore: SecureConnectionStore(),
      linkSource: AndroidLinkSource(),
      companionClient: CompanionClient(),
    ),
  );
}
