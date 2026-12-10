import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../connection/connection_profile.dart';
import '../models/mobile_models.dart';
import '../network/companion_client.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({
    required this.profile,
    required this.client,
    required this.onDisconnect,
    super.key,
  });

  final ConnectionProfile profile;
  final CompanionClient client;
  final VoidCallback onDisconnect;

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  Map<String, Object?> _config = const {};
  List<ComputerRow> _computers = const [];
  List<BotSummary> _bots = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final answers = await Future.wait([
        widget.client.config(widget.profile),
        widget.client.computers(widget.profile),
        widget.client.bots(widget.profile, messages: 0),
      ]);
      if (!mounted) return;
      setState(() {
        _config = answers[0] as Map<String, Object?>;
        _computers = answers[1] as List<ComputerRow>;
        _bots = answers[2] as List<BotSummary>;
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

  Future<void> _editProvider(ProviderSpec provider) async {
    final status = _providerStatus(provider);
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ProviderSheet(
        profile: widget.profile,
        client: widget.client,
        provider: provider,
        configured: status.configured,
        last4: status.last4,
      ),
    );
    if (changed == true) await _load();
  }

  _ProviderStatus _providerStatus(ProviderSpec provider) {
    final record = _config[provider.id];
    if (record is! Map) return const _ProviderStatus(false, null);
    return _ProviderStatus(
      record['configured'] == true,
      record['last4'] is String ? record['last4'] as String : null,
    );
  }

  String _botName(String id) =>
      _bots.where((bot) => bot.id == id).map((bot) => bot.name).firstOrNull ??
      id;

  @override
  Widget build(BuildContext context) {
    if (_loading && _config.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _config.isEmpty) {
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
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const _SectionTitle(
            title: 'Computers',
            subtitle: 'Where your bots work',
          ),
          if (_computers.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.computer_rounded),
                title: Text('No computer status yet'),
                subtitle: Text('Bots can still answer without a screen.'),
              ),
            )
          else
            for (final computer in _computers)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(_computerIcon(computer.kind)),
                  title: Text(_botName(computer.botId)),
                  subtitle: Text(
                    '${computer.name ?? _computerLabel(computer.kind)} · ${_stateLabel(computer.state)}',
                  ),
                  trailing: _StateDot(state: computer.state),
                ),
              ),
          const SizedBox(height: 16),
          const _SectionTitle(
            title: 'AI providers',
            subtitle: 'Keys stay encrypted on your OpenMausBot computer',
          ),
          for (final provider in providerSpecs)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: () => _editProvider(provider),
                leading: CircleAvatar(
                  child: Text(provider.label.characters.first),
                ),
                title: Text(provider.label),
                subtitle: Builder(
                  builder: (context) {
                    final status = _providerStatus(provider);
                    return Text(status.configured
                        ? status.last4 == null
                            ? 'Connected'
                            : 'Connected · ••••${status.last4}'
                        : 'Add API key');
                  },
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
          const SizedBox(height: 16),
          const _SectionTitle(title: 'Connection'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_done_outlined),
                  title: Text(widget.profile.serverName),
                  subtitle: Text(widget.profile.origin.host),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.link_off_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Disconnect phone',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onTap: widget.onDisconnect,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _computerIcon(String kind) => switch (kind) {
        'cloud' => Icons.cloud_outlined,
        'browser' => Icons.language_rounded,
        'local' => Icons.laptop_rounded,
        'vm' => Icons.desktop_windows_outlined,
        'vps' => Icons.dns_outlined,
        _ => Icons.computer_outlined,
      };

  String _computerLabel(String kind) => switch (kind) {
        'cloud' => 'Cloud desktop',
        'browser' => 'Built-in browser',
        'local' => 'This computer',
        'vm' => 'Local VM',
        'vps' => 'Server desktop',
        'off' => 'No screen',
        _ => 'Automatic',
      };

  String _stateLabel(String state) => switch (state) {
        'ready' => 'Ready',
        'asleep' => 'Asleep',
        'starting' => 'Starting',
        'unreachable' => 'Unreachable',
        'none' => 'Not running',
        _ => 'Unknown',
      };
}

class _ProviderStatus {
  const _ProviderStatus(this.configured, this.last4);

  final bool configured;
  final String? last4;
}

class _ProviderSheet extends StatefulWidget {
  const _ProviderSheet({
    required this.profile,
    required this.client,
    required this.provider,
    required this.configured,
    required this.last4,
  });

  final ConnectionProfile profile;
  final CompanionClient client;
  final ProviderSpec provider;
  final bool configured;
  final String? last4;

  @override
  State<_ProviderSheet> createState() => _ProviderSheetState();
}

class _ProviderSheetState extends State<_ProviderSheet> {
  final _key = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _result;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save(String value, {bool remove = false}) async {
    if (value.isEmpty && !remove) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      await widget.client.saveProviderKey(
        widget.profile,
        widget.provider,
        value,
        firstKey: !widget.configured,
      );
      final result = value.isEmpty
          ? 'Removed'
          : await widget.client.testProviderKey(
              widget.profile,
              widget.provider,
            );
      _key.clear();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = result;
      });
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (mounted) Navigator.pop(context, true);
    } on CompanionException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.provider.label,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              widget.configured
                  ? 'A key ending in ${widget.last4 ?? '••••'} is saved.'
                  : 'Paste a key to connect this provider.',
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('provider-key'),
              controller: _key,
              autofocus: !widget.configured,
              obscureText: !_show,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: widget.configured ? 'Replacement key' : 'API key',
                hintText: widget.provider.placeholder,
                suffixIcon: IconButton(
                  tooltip: _show ? 'Hide key' : 'Show key',
                  onPressed: () => setState(() => _show = !_show),
                  icon: Icon(_show
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                ),
              ),
              onSubmitted: _busy ? null : _save,
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_result != null) ...[
              const SizedBox(height: 10),
              Text(_result!),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _busy ? null : () => _save(_key.text.trim()),
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.configured ? 'Replace key' : 'Save and test'),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => launchUrl(
                    widget.provider.help,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('Get a key'),
                ),
                const Spacer(),
                if (widget.configured)
                  TextButton(
                    onPressed: _busy ? null : () => _save('', remove: true),
                    child: const Text('Remove key'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          if (subtitle != null)
            Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _StateDot extends StatelessWidget {
  const _StateDot({required this.state});

  final String state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = switch (state) {
      'ready' => colors.primary,
      'starting' => colors.tertiary,
      'unreachable' => colors.error,
      _ => colors.outline,
    };
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
