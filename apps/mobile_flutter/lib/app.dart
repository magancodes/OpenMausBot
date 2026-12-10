import 'package:flutter/material.dart';

import 'standalone/direct_chat_screen.dart';
import 'standalone/direct_client.dart';
import 'standalone/direct_store.dart';
import 'standalone/provider_profile.dart';
import 'standalone/provider_setup_screen.dart';
import 'theme/maus_theme.dart';

class MausBotApp extends StatefulWidget {
  const MausBotApp({
    required this.store,
    required this.client,
    super.key,
  });

  final DirectStore store;
  final DirectChatClient client;

  @override
  State<MausBotApp> createState() => _MausBotAppState();
}

class _MausBotAppState extends State<MausBotApp> {
  ProviderProfile? _profile;
  bool _loading = true;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final profile = await widget.store.readProfile();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _loading = false;
    });
  }

  Future<void> _save(ProviderProfile profile) async {
    await widget.store.writeProfile(profile);
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _editing = false;
    });
  }

  Future<void> _forget() async {
    widget.client.cancelActive();
    await Future.wait([
      widget.store.clearProfile(),
      widget.store.clearMessages(),
    ]);
    if (!mounted) return;
    setState(() {
      _profile = null;
      _editing = false;
    });
  }

  @override
  void dispose() {
    widget.client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Maus',
      theme: MausTheme.light,
      darkTheme: MausTheme.dark,
      themeMode: ThemeMode.system,
      home: _loading
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : _profile == null || _editing
              ? ProviderSetupScreen(
                  initialProfile: _editing ? _profile : null,
                  onSaved: _save,
                  onCancel:
                      _editing ? () => setState(() => _editing = false) : null,
                  onForget: _editing ? _forget : null,
                )
              : DirectChatScreen(
                  profile: _profile!,
                  client: widget.client,
                  store: widget.store,
                  onConfigure: () => setState(() => _editing = true),
                ),
    );
  }
}
