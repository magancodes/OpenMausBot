import 'dart:async';

import 'package:flutter/material.dart';

import 'connection/connection_profile.dart';
import 'connection/connection_store.dart';
import 'connection/link_source.dart';
import 'home/home_screen.dart';
import 'network/companion_client.dart';
import 'onboarding/onboarding_screen.dart';
import 'theme/maus_theme.dart';

class MausBotApp extends StatefulWidget {
  const MausBotApp({
    required this.connectionStore,
    required this.linkSource,
    required this.companionClient,
    super.key,
  });

  final ConnectionStore connectionStore;
  final LinkSource linkSource;
  final CompanionClient companionClient;

  @override
  State<MausBotApp> createState() => _MausBotAppState();
}

class _MausBotAppState extends State<MausBotApp> {
  StreamSubscription<Uri>? _linkSubscription;
  ConnectionProfile? _profile;
  Uri? _incomingLink;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _linkSubscription = widget.linkSource.links.listen(_receiveLink);
    _restore();
  }

  Future<void> _restore() async {
    final results = await Future.wait<Object?>([
      widget.connectionStore.read(),
      widget.linkSource.initialLink(),
    ]);
    if (!mounted) return;
    setState(() {
      _profile = results[0] as ConnectionProfile?;
      _incomingLink = results[1] as Uri?;
      _loading = false;
    });
  }

  void _receiveLink(Uri link) {
    if (!mounted) return;
    setState(() {
      _incomingLink = link;
      _profile = null;
    });
  }

  Future<void> _connected(ConnectionProfile profile) async {
    await widget.connectionStore.write(profile);
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _incomingLink = null;
    });
  }

  Future<void> _disconnect() async {
    await widget.connectionStore.clear();
    if (!mounted) return;
    setState(() => _profile = null);
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    widget.linkSource.dispose();
    widget.companionClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OpenMausBot',
      theme: MausTheme.light,
      darkTheme: MausTheme.dark,
      themeMode: ThemeMode.system,
      home: _loading
          ? const _LaunchScreen()
          : _profile == null
              ? OnboardingScreen(
                  initialLink: _incomingLink,
                  client: widget.companionClient,
                  onConnected: _connected,
                )
              : HomeScreen(
                  profile: _profile!,
                  client: widget.companionClient,
                  onDisconnect: _disconnect,
                ),
    );
  }
}

class _LaunchScreen extends StatelessWidget {
  const _LaunchScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
