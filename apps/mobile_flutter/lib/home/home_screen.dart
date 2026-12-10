import 'package:flutter/material.dart';

import '../chat/chat_screen.dart';
import '../connection/connection_profile.dart';
import '../models/mobile_models.dart';
import '../network/companion_client.dart';
import 'apps_screen.dart';
import 'more_screen.dart';
import 'routines_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.profile,
    required this.client,
    required this.onDisconnect,
    super.key,
  });

  final ConnectionProfile profile;
  final CompanionClient client;
  final VoidCallback onDisconnect;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _botsKey = GlobalKey<BotsScreenState>();
  final _routinesKey = GlobalKey<RoutinesScreenState>();
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      BotsScreen(
        key: _botsKey,
        profile: widget.profile,
        client: widget.client,
      ),
      RoutinesScreen(
        key: _routinesKey,
        profile: widget.profile,
        client: widget.client,
      ),
      AppsScreen(profile: widget.profile, client: widget.client),
      MoreScreen(
        profile: widget.profile,
        client: widget.client,
        onDisconnect: widget.onDisconnect,
      ),
    ];
    const titles = ['Bots', 'Automations', 'Apps', 'More'];
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titles[_index]),
            Text(
              widget.profile.serverName,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
      body: IndexedStack(index: _index, children: pages),
      floatingActionButton: _index == 0
          ? FloatingActionButton(
              tooltip: 'New bot',
              onPressed: () => _botsKey.currentState?.createBot(),
              child: const Icon(Icons.add_rounded),
            )
          : _index == 1
              ? FloatingActionButton(
                  tooltip: 'New automation',
                  onPressed: () => _routinesKey.currentState?.createRoutine(),
                  child: const Icon(Icons.add_rounded),
                )
              : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy_rounded),
            label: 'Bots',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule_rounded),
            label: 'Automations',
          ),
          NavigationDestination(
            icon: Icon(Icons.widgets_outlined),
            selectedIcon: Icon(Icons.widgets_rounded),
            label: 'Apps',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz_rounded),
            label: 'More',
          ),
        ],
      ),
    );
  }
}

class BotsScreen extends StatefulWidget {
  const BotsScreen({
    required this.profile,
    required this.client,
    super.key,
  });

  final ConnectionProfile profile;
  final CompanionClient client;

  @override
  State<BotsScreen> createState() => BotsScreenState();
}

class BotsScreenState extends State<BotsScreen> {
  late Future<List<BotSummary>> _bots;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() => _bots = widget.client.bots(widget.profile));
  }

  Future<void> createBot() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _NewBotDialog(),
    );
    if (name == null || name.trim().isEmpty) return;
    try {
      final bot = await widget.client.createBot(widget.profile, name);
      if (!mounted) return;
      _reload();
      await _open(bot);
    } on CompanionException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _open(BotSummary bot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ChatScreen(
          profile: widget.profile,
          client: widget.client,
          initialBot: bot,
        ),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<BotSummary>>(
      future: _bots,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final message = snapshot.error is CompanionException
              ? (snapshot.error as CompanionException).message
              : 'Could not load your bots.';
          return _LoadError(message: message, onRetry: _reload);
        }
        final bots = snapshot.data ?? const [];
        if (bots.isEmpty) {
          return _EmptyBots(onCreate: createBot);
        }
        return RefreshIndicator(
          onRefresh: () async {
            _reload();
            await _bots;
          },
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: bots.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _BotRow(
              bot: bots[index],
              onTap: () => _open(bots[index]),
            ),
          ),
        );
      },
    );
  }
}

class _NewBotDialog extends StatefulWidget {
  const _NewBotDialog();

  @override
  State<_NewBotDialog> createState() => _NewBotDialogState();
}

class _NewBotDialogState extends State<_NewBotDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New bot'),
      content: TextField(
        key: const Key('new-bot-name'),
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Name'),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _name.text),
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _BotRow extends StatelessWidget {
  const _BotRow({required this.bot, required this.onTap});

  final BotSummary bot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final recent = bot.messages.lastOrNull;
    final subtitle = recent?.text.isNotEmpty == true
        ? recent!.text
        : bot.title.isNotEmpty
            ? bot.title
            : bot.description;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        minTileHeight: 78,
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          child: Text(bot.name.characters.first.toUpperCase()),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                bot.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (bot.busy)
              const SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (bot.unread)
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
        subtitle: subtitle.isEmpty
            ? Text(bot.modelName ?? 'Ready')
            : Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _EmptyBots extends StatelessWidget {
  const _EmptyBots({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.smart_toy_outlined, size: 48),
            const SizedBox(height: 16),
            Text('Build your AI team',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Each bot keeps its own conversations, tools and work.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onCreate, child: const Text('Create bot')),
          ],
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

extension<T> on List<T> {
  T? get lastOrNull => isEmpty ? null : last;
}
