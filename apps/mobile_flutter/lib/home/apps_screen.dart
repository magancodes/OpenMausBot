import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../connection/connection_profile.dart';
import '../models/mobile_models.dart';
import '../network/companion_client.dart';

class AppsScreen extends StatefulWidget {
  const AppsScreen({
    required this.profile,
    required this.client,
    super.key,
  });

  final ConnectionProfile profile;
  final CompanionClient client;

  @override
  State<AppsScreen> createState() => _AppsScreenState();
}

class _AppsScreenState extends State<AppsScreen> {
  final _search = TextEditingController();
  List<AppConnector> _apps = const [];
  bool _loading = true;
  String? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final apps = await widget.client.connectors(widget.profile);
      if (!mounted) return;
      apps.sort((a, b) {
        if (a.connected != b.connected) return a.connected ? -1 : 1;
        return a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });
      setState(() {
        _apps = apps;
        _loading = false;
        _error = null;
      });
    } on CompanionException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _connect(AppConnector app) async {
    setState(() => _busy = app.slug);
    try {
      final url = await widget.client.authorizeConnector(
        widget.profile,
        app.slug,
      );
      final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!opened) {
        throw const CompanionException('The sign-in page could not be opened.');
      }
      if (!mounted) return;
      setState(() {
        _apps = _apps
            .map((item) =>
                item.slug == app.slug ? item.copyWith(pending: true) : item)
            .toList(growable: false);
      });
      unawaited(Future<void>.delayed(const Duration(seconds: 3), _load));
    } on CompanionException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _disconnect(AppConnector app) async {
    final account = app.accounts.firstOrNull;
    if (account == null) return;
    setState(() => _busy = app.slug);
    try {
      await widget.client.disconnectConnector(
        widget.profile,
        app.slug,
        account.id,
      );
      if (!mounted) return;
      await _load();
    } on CompanionException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _apps.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _apps.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    final query = _search.text.trim().toLowerCase();
    final shown = _apps
        .where((app) =>
            query.isEmpty ||
            app.label.toLowerCase().contains(query) ||
            app.blurb.toLowerCase().contains(query))
        .toList(growable: false);
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            sliver: SliverToBoxAdapter(
              child: TextField(
                key: const Key('app-search'),
                controller: _search,
                decoration: const InputDecoration(
                  hintText: 'Search apps',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
          ),
          if (shown.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('No apps found.')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList.separated(
                itemCount: shown.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final app = shown[index];
                  final busy = _busy == app.slug;
                  return Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      minTileHeight: 78,
                      leading: CircleAvatar(
                        child: Text(app.label.characters.first.toUpperCase()),
                      ),
                      title: Text(app.label),
                      subtitle: Text(
                        app.connected
                            ? app.accounts.firstOrNull?.label ?? 'Connected'
                            : app.pending
                                ? 'Waiting for sign-in'
                                : app.blurb,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: busy
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : app.connected
                              ? PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'disconnect') {
                                      _disconnect(app);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'disconnect',
                                      child: Text('Disconnect'),
                                    ),
                                  ],
                                )
                              : TextButton(
                                  onPressed: () => _connect(app),
                                  child: Text(
                                      app.pending ? 'Continue' : 'Connect'),
                                ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
