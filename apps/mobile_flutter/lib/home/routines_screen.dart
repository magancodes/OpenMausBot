import 'package:flutter/material.dart';

import '../connection/connection_profile.dart';
import '../models/mobile_models.dart';
import '../network/companion_client.dart';

class RoutinesScreen extends StatefulWidget {
  const RoutinesScreen({
    required this.profile,
    required this.client,
    super.key,
  });

  final ConnectionProfile profile;
  final CompanionClient client;

  @override
  State<RoutinesScreen> createState() => RoutinesScreenState();
}

class RoutinesScreenState extends State<RoutinesScreen> {
  List<RoutineSummary> _routines = const [];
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
        widget.client.routines(widget.profile),
        widget.client.bots(widget.profile, messages: 0),
      ]);
      if (!mounted) return;
      setState(() {
        _routines = answers[0] as List<RoutineSummary>;
        _bots = answers[1] as List<BotSummary>;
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

  Future<void> createRoutine() async {
    if (_bots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a bot before adding automation.')),
      );
      return;
    }
    final input = await showDialog<_RoutineInput>(
      context: context,
      builder: (context) => _NewRoutineDialog(bots: _bots),
    );
    if (input == null) return;
    try {
      final routine = await widget.client.createRoutine(
        widget.profile,
        botId: input.botId,
        name: input.name,
        prompt: input.prompt,
        everyMinutes: input.everyMinutes,
      );
      if (!mounted) return;
      setState(() => _routines = [routine, ..._routines]);
    } on CompanionException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _toggle(RoutineSummary routine, bool enabled) async {
    setState(() => _replace(routine.copyWith(enabled: enabled)));
    try {
      final saved = await widget.client
          .setRoutineEnabled(widget.profile, routine, enabled);
      if (mounted) setState(() => _replace(saved));
    } on CompanionException catch (error) {
      if (!mounted) return;
      setState(() => _replace(routine));
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void _replace(RoutineSummary routine) {
    _routines = _routines
        .map((item) => item.id == routine.id ? routine : item)
        .toList(growable: false);
  }

  Future<void> _run(RoutineSummary routine) async {
    try {
      await widget.client.runRoutine(widget.profile, routine.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${routine.name} started')),
      );
    } on CompanionException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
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
    if (_routines.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.schedule_outlined, size: 48),
              const SizedBox(height: 16),
              Text('Work that runs itself',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text(
                'Ask a bot to check, report or prepare something on a schedule.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: createRoutine,
                child: const Text('New automation'),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: _routines.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final routine = _routines[index];
          final botName = _bots
              .where((bot) => bot.id == routine.botId)
              .map((bot) => bot.name)
              .firstOrNull;
          return Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(routine.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(
                          botName == null
                              ? routine.prompt
                              : '$botName · ${routine.prompt}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          routine.enabled
                              ? _nextRun(routine.nextRunAt)
                              : 'Paused',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Run now',
                    onPressed: () => _run(routine),
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                  Switch(
                    value: routine.enabled,
                    onChanged: (value) => _toggle(routine, value),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _nextRun(int? value) {
    if (value == null) return 'On schedule';
    final date = DateTime.fromMillisecondsSinceEpoch(value).toLocal();
    final now = DateTime.now();
    final day = DateUtils.isSameDay(now, date)
        ? 'Today'
        : DateUtils.isSameDay(now.add(const Duration(days: 1)), date)
            ? 'Tomorrow'
            : '${date.day}/${date.month}';
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day at ${date.hour}:$minute';
  }
}

class _RoutineInput {
  const _RoutineInput({
    required this.botId,
    required this.name,
    required this.prompt,
    required this.everyMinutes,
  });

  final String botId;
  final String name;
  final String prompt;
  final int everyMinutes;
}

class _NewRoutineDialog extends StatefulWidget {
  const _NewRoutineDialog({required this.bots});

  final List<BotSummary> bots;

  @override
  State<_NewRoutineDialog> createState() => _NewRoutineDialogState();
}

class _NewRoutineDialogState extends State<_NewRoutineDialog> {
  final _name = TextEditingController();
  final _prompt = TextEditingController();
  late String _botId = widget.bots.first.id;
  int _minutes = 1440;

  @override
  void dispose() {
    _name.dispose();
    _prompt.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.text.trim().isEmpty || _prompt.text.trim().isEmpty) return;
    Navigator.pop(
      context,
      _RoutineInput(
        botId: _botId,
        name: _name.text.trim(),
        prompt: _prompt.text.trim(),
        everyMinutes: _minutes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New automation'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Bot'),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _botId,
                  isExpanded: true,
                  items: [
                    for (final bot in widget.bots)
                      DropdownMenuItem(value: bot.id, child: Text(bot.name)),
                  ],
                  onChanged: (value) =>
                      setState(() => _botId = value ?? _botId),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _prompt,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Instructions'),
            ),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Runs'),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _minutes,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 60, child: Text('Every hour')),
                    DropdownMenuItem(value: 360, child: Text('Every 6 hours')),
                    DropdownMenuItem(value: 1440, child: Text('Every day')),
                    DropdownMenuItem(value: 10080, child: Text('Every week')),
                  ],
                  onChanged: (value) =>
                      setState(() => _minutes = value ?? _minutes),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Create')),
      ],
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
