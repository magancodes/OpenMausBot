import 'package:flutter/material.dart';

import 'app.dart';
import 'standalone/direct_client.dart';
import 'standalone/direct_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MausBotApp(
      store: SecureDirectStore(),
      client: ProviderChatClient(),
    ),
  );
}
