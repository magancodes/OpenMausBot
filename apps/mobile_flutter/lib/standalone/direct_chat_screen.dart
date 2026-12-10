import 'dart:async';

import 'package:flutter/material.dart';

import 'direct_client.dart';
import 'direct_store.dart';
import 'provider_profile.dart';

class DirectChatScreen extends StatefulWidget {
  const DirectChatScreen({
    required this.profile,
    required this.client,
    required this.store,
    required this.onConfigure,
    super.key,
  });

  final ProviderProfile profile;
  final DirectChatClient client;
  final DirectStore store;
  final VoidCallback onConfigure;

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <DirectMessage>[];
  StreamSubscription<String>? _reply;
  Completer<void>? _activeDone;
  bool _loading = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final messages = await widget.store.readMessages();
    if (!mounted) return;
    setState(() {
      _messages.addAll(messages.where((message) => message.text.isNotEmpty));
      _loading = false;
    });
    _scrollToEnd();
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _sending) return;
    _composer.clear();
    final user = DirectMessage(role: 'user', text: text, at: DateTime.now());
    final assistant = DirectMessage(
      role: 'assistant',
      text: '',
      at: DateTime.now(),
    );
    setState(() {
      _messages.add(user);
      _messages.add(assistant);
      _sending = true;
    });
    await widget.store.writeMessages(_messages);
    _scrollToEnd();
    final requestMessages = _messages.sublist(0, _messages.length - 1);
    final index = _messages.length - 1;
    final done = Completer<void>();
    _activeDone = done;
    _reply = widget.client.streamReply(widget.profile, requestMessages).listen(
      (delta) {
        if (!mounted || index >= _messages.length) return;
        final current = _messages[index];
        setState(() {
          _messages[index] = DirectMessage(
            role: current.role,
            text: current.text + delta,
            at: current.at,
          );
        });
        _scrollToEnd();
      },
      onError: (Object error) {
        if (mounted) {
          final message = error is DirectChatException
              ? error.message
              : 'The provider request failed.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          );
        }
        if (!done.isCompleted) done.complete();
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
      cancelOnError: true,
    );
    await done.future;
    if (!mounted) return;
    _activeDone = null;
    if (index >= _messages.length) {
      setState(() => _sending = false);
      return;
    }
    if (_messages[index].text.isEmpty) {
      _messages.removeAt(index);
    }
    setState(() => _sending = false);
    await widget.store.writeMessages(_messages);
  }

  Future<void> _newChat() async {
    widget.client.cancelActive();
    await _reply?.cancel();
    if (_activeDone case final done? when !done.isCompleted) done.complete();
    await widget.store.clearMessages();
    if (!mounted) return;
    setState(() {
      _messages.clear();
      _sending = false;
    });
  }

  Future<void> _stop() async {
    widget.client.cancelActive();
    await _reply?.cancel();
    if (_activeDone case final done? when !done.isCompleted) done.complete();
    if (!mounted) return;
    setState(() => _sending = false);
    if (_messages.isNotEmpty && _messages.last.text.isEmpty) {
      setState(() => _messages.removeLast());
    }
    await widget.store.writeMessages(_messages);
  }

  void _scrollToEnd() {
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
    _reply?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Maus'),
            Text(
              widget.profile.model,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'New chat',
            onPressed: _newChat,
            icon: const Icon(Icons.edit_square),
          ),
          IconButton(
            tooltip: 'Provider settings',
            onPressed: widget.onConfigure,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                      ? const _EmptyChat()
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) =>
                              _MessageBubble(message: _messages[index]),
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: TextField(
                key: const Key('composer'),
                controller: _composer,
                minLines: 1,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'Ask anything',
                  suffixIcon: IconButton.filled(
                    key: Key(_sending ? 'stop' : 'send'),
                    onPressed: _sending ? _stop : _send,
                    icon: Icon(_sending
                        ? Icons.stop_rounded
                        : Icons.arrow_upward_rounded),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 48,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 18),
            Text(
              'What do you want to know?',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final DirectMessage message;

  @override
  Widget build(BuildContext context) {
    final user = message.role == 'user';
    final colors = Theme.of(context).colorScheme;
    if (!user) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          message.text.isEmpty ? 'Thinking…' : message.text,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.45),
        ),
      );
    }
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(message.text),
      ),
    );
  }
}
