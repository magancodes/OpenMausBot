import 'dart:async';

import 'package:flutter/material.dart';

import '../connection/connection_profile.dart';
import '../models/mobile_models.dart';
import '../network/companion_client.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    required this.profile,
    required this.client,
    required this.initialBot,
    super.key,
  });

  final ConnectionProfile profile;
  final CompanionClient client;
  final BotSummary initialBot;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  StreamSubscription<Map<String, Object?>>? _events;
  late BotSummary _bot;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  String? _streamItem;

  @override
  void initState() {
    super.initState();
    _bot = widget.initialBot;
    _connect();
    _load();
  }

  Future<void> _load() async {
    try {
      final bot = await widget.client.bot(widget.profile, _bot.id);
      if (!mounted) return;
      setState(() {
        _bot = bot;
        _loading = false;
        _error = null;
      });
      unawaited(widget.client.markRead(widget.profile, bot.id, bot.threadId));
      _scrollDown();
    } on CompanionException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  void _connect() {
    _events?.cancel();
    _events = widget.client.events(widget.profile).listen(
      _frame,
      onError: (Object error) {
        if (!mounted) return;
        setState(() => _error = error is CompanionException
            ? error.message
            : 'Live updates disconnected.');
      },
    );
  }

  void _frame(Map<String, Object?> frame) {
    if (!mounted) return;
    if (frame['kind'] == 'message' && frame['threadId'] == _bot.threadId) {
      final record = frame['message'];
      final message = record is Map ? ChatMessage.fromJson(record) : null;
      if (message == null) return;
      setState(() {
        _bot = _bot.copyWith(
          messages: _upsert(_bot.messages, message),
          busy: message.role == 'bot' ? false : _bot.busy,
          unread: false,
        );
        if (message.role == 'bot' &&
            message.itemId != null &&
            message.itemId == _streamItem) {
          _bot = _bot.copyWith(
            messages: _bot.messages
                .where((item) => item.id != 'stream-${message.itemId}')
                .toList(growable: false),
          );
          _streamItem = null;
        }
      });
      _scrollDown();
      return;
    }
    if (frame['kind'] != 'runtime') return;
    final raw = frame['event'];
    if (raw is! Map || raw['threadId'] != _bot.threadId) return;
    final type = raw['type'];
    if (type == 'content.delta' && raw['streamKind'] == 'assistant_text') {
      final item = raw['itemId']?.toString();
      final delta = raw['delta'];
      if (item == null || delta is! String) return;
      setState(() {
        _streamItem = item;
        final id = 'stream-$item';
        final current = _bot.messages.where((message) => message.id == id);
        final text = current.isEmpty ? delta : '${current.first.text}$delta';
        _bot = _bot.copyWith(
          busy: true,
          messages: _upsert(
            _bot.messages,
            ChatMessage(
              id: id,
              role: 'bot',
              kind: 'text',
              text: text,
              at: DateTime.now().millisecondsSinceEpoch,
              itemId: item,
              pending: true,
            ),
          ),
        );
      });
      _scrollDown();
    } else if (type == 'item.completed' &&
        raw['itemType'] == 'assistant_text' &&
        raw['text'] is String) {
      final item = raw['itemId']?.toString() ?? _streamItem;
      if (item == null) return;
      setState(() {
        _streamItem = item;
        _bot = _bot.copyWith(
          messages: _upsert(
            _bot.messages,
            ChatMessage(
              id: 'stream-$item',
              role: 'bot',
              kind: 'text',
              text: raw['text'] as String,
              at: DateTime.now().millisecondsSinceEpoch,
              itemId: item,
              pending: true,
            ),
          ),
        );
      });
    } else if (type == 'turn.completed') {
      setState(() {
        _sending = false;
        _bot = _bot.copyWith(busy: false);
      });
      unawaited(_refreshAfterTurn());
    }
  }

  Future<void> _refreshAfterTurn() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    try {
      final bot = await widget.client.bot(widget.profile, _bot.id);
      if (!mounted || bot.threadId != _bot.threadId) return;
      setState(() {
        _bot = bot;
        _streamItem = null;
      });
      _scrollDown();
    } catch (_) {}
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _sending) return;
    final sendId = CompanionClient.requestId();
    final optimistic = ChatMessage(
      id: 'optimistic-$sendId',
      role: 'user',
      kind: 'text',
      text: text,
      at: DateTime.now().millisecondsSinceEpoch,
      sendId: sendId,
      pending: true,
    );
    _composer.clear();
    setState(() {
      _sending = true;
      _error = null;
      _bot = _bot.copyWith(
        busy: true,
        messages: [..._bot.messages, optimistic],
      );
    });
    _scrollDown();
    try {
      final response = await widget.client.sendMessage(
        widget.profile,
        botId: _bot.id,
        threadId: _bot.threadId,
        text: text,
        sendId: sendId,
      );
      final record = response['message'];
      final confirmed = record is Map ? ChatMessage.fromJson(record) : null;
      if (!mounted || confirmed == null) return;
      setState(() => _bot = _bot.copyWith(
            messages: _upsert(_bot.messages, confirmed),
          ));
    } on CompanionException catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error.message;
        _bot = _bot.copyWith(
          busy: false,
          messages: _bot.messages
              .map((message) => message.sendId == sendId
                  ? message.copyWith(pending: false, failed: true)
                  : message)
              .toList(growable: false),
        );
      });
    }
  }

  Future<void> _stop() async {
    try {
      await widget.client.interrupt(widget.profile, _bot.id, _bot.threadId);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _bot = _bot.copyWith(busy: false);
      });
    } on CompanionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _newThread() async {
    try {
      final bot = await widget.client.createThread(widget.profile, _bot.id);
      if (!mounted) return;
      setState(() {
        _bot = bot;
        _sending = false;
        _streamItem = null;
        _error = null;
      });
    } on CompanionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _showThreads() async {
    final selected = await showModalBottomSheet<BotThread>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            const ListTile(
              title: Text('Conversations'),
              subtitle: Text('Choose where to continue'),
            ),
            for (final thread in _bot.tasks)
              ListTile(
                selected: thread.id == _bot.threadId,
                leading: Icon(thread.unread
                    ? Icons.mark_chat_unread_rounded
                    : Icons.chat_bubble_outline_rounded),
                title: Text(thread.title),
                onTap: () => Navigator.pop(context, thread),
              ),
          ],
        ),
      ),
    );
    if (selected == null || selected.id == _bot.threadId) return;
    setState(() => _loading = true);
    try {
      final bot = await widget.client.openThread(
        widget.profile,
        _bot.id,
        selected.id,
      );
      if (!mounted) return;
      setState(() {
        _bot = bot;
        _loading = false;
        _streamItem = null;
      });
      _scrollDown();
    } on CompanionException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _events?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentThread = _bot.tasks
        .where((thread) => thread.id == _bot.threadId)
        .map((thread) => thread.title)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _showThreads,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_bot.name, overflow: TextOverflow.ellipsis),
                Text(
                  currentThread ?? _bot.modelName ?? 'Conversation',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'New conversation',
            onPressed: _newThread,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              actions: [
                TextButton(
                  onPressed: () {
                    setState(() => _error = null);
                    _connect();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _bot.messages.isEmpty
                    ? _EmptyChat(bot: _bot)
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
                        itemCount: _bot.messages.length,
                        itemBuilder: (context, index) => _MessageBubble(
                          message: _bot.messages[index],
                          botName: _bot.name,
                        ),
                      ),
          ),
          _Composer(
            controller: _composer,
            busy: _sending || _bot.busy,
            onSend: _send,
            onStop: _stop,
          ),
        ],
      ),
    );
  }
}

List<ChatMessage> _upsert(List<ChatMessage> messages, ChatMessage next) {
  final index = messages.indexWhere((message) =>
      message.id == next.id ||
      (next.sendId != null && message.sendId == next.sendId));
  if (index < 0) return [...messages, next];
  final copy = [...messages];
  copy[index] = next;
  return copy;
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.bot});

  final BotSummary bot;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              child: Text(bot.name.characters.first.toUpperCase()),
            ),
            const SizedBox(height: 16),
            Text(bot.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              bot.description.isEmpty
                  ? 'Send a message to get started.'
                  : bot.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.botName});

  final ChatMessage message;
  final String botName;

  @override
  Widget build(BuildContext context) {
    final user = message.role == 'user';
    final special = message.kind != 'text';
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: user ? 'You' : botName,
      child: Align(
        alignment: user ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * (user ? .86 : .94),
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: special
                ? colors.surfaceContainerLow
                : user
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
            border: special ? Border.all(color: colors.outlineVariant) : null,
            borderRadius: BorderRadius.circular(20).copyWith(
              bottomRight: user ? const Radius.circular(6) : null,
              bottomLeft: user ? null : const Radius.circular(6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (special)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    _kindLabel(message.kind),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              SelectableText(message.text.isEmpty ? 'Update' : message.text),
              if (message.pending || message.failed)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    message.failed ? 'Not sent' : 'Sending…',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: message.failed ? colors.error : null,
                        ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _kindLabel(String kind) => switch (kind) {
        'activity' => 'Activity',
        'options' => 'Question',
        'secret' => 'Secure request',
        'signin' => 'Sign in',
        'routine.run' => 'Automation',
        _ => 'Update',
      };
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.busy,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        color: colors.surface,
        child: TextField(
          key: const Key('chat-composer'),
          controller: controller,
          minLines: 1,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) {
            if (!busy) onSend();
          },
          decoration: InputDecoration(
            hintText: 'Message your bot',
            suffixIcon: Padding(
              padding: const EdgeInsets.all(6),
              child: IconButton.filled(
                tooltip: busy ? 'Stop' : 'Send',
                onPressed: busy ? onStop : onSend,
                icon: Icon(
                    busy ? Icons.stop_rounded : Icons.arrow_upward_rounded),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
