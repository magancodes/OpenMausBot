import 'package:flutter/material.dart';

import '../connection/connection_profile.dart';
import '../connection/pairing_invite.dart';
import '../network/companion_client.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    required this.initialLink,
    required this.client,
    required this.onConnected,
    super.key,
  });

  final Uri? initialLink;
  final CompanionClient client;
  final ValueChanged<ConnectionProfile> onConnected;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final TextEditingController _linkController;
  PairingInvite? _invite;
  String? _error;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    _linkController = TextEditingController(
      text: widget.initialLink?.toString() ?? '',
    );
    if (widget.initialLink != null) _readInvite();
  }

  @override
  void didUpdateWidget(covariant OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialLink != oldWidget.initialLink &&
        widget.initialLink != null) {
      _linkController.text = widget.initialLink.toString();
      _readInvite();
    }
  }

  void _readInvite() {
    try {
      final invite = PairingInvite.parse(_linkController.text);
      setState(() {
        _invite = invite;
        _error = null;
      });
    } on PairingInviteException catch (error) {
      setState(() {
        _invite = null;
        _error = error.message;
      });
    }
  }

  Future<void> _connect() async {
    _readInvite();
    final invite = _invite;
    if (invite == null) return;
    setState(() {
      _connecting = true;
      _error = null;
    });
    try {
      final profile = await widget.client.pair(invite);
      if (mounted) widget.onConnected(profile);
    } on PairingInviteException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on CompanionException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(alignment: Alignment.center, child: _MausMark()),
                  const SizedBox(height: 28),
                  Text(
                    'Your AI team, wherever you are',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Connect this phone to the same bots, conversations, and cloud computer you use in OpenMausBot.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.45,
                        ),
                  ),
                  const SizedBox(height: 32),
                  TextField(
                    key: const Key('pairing-link'),
                    controller: _linkController,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) {
                      if (_error != null || _invite != null) {
                        setState(() {
                          _error = null;
                          _invite = null;
                        });
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Phone pairing link',
                      hintText: 'openmausbot://pair?…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_invite case final invite?) ...[
                    const SizedBox(height: 12),
                    _ConnectionPreview(invite: invite),
                  ],
                  if (_error case final error?) ...[
                    const SizedBox(height: 12),
                    Text(
                      error,
                      key: const Key('pairing-error'),
                      style: TextStyle(color: colors.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('connect'),
                    onPressed: _connecting ? null : _connect,
                    child: _connecting
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Connect phone'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Create a phone pairing link from Settings → Devices on your computer or Cloud.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectionPreview extends StatelessWidget {
  const _ConnectionPreview({required this.invite});

  final PairingInvite invite;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.lock_outline_rounded),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invite.name ?? 'OpenMausBot computer',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    invite.endpoints
                            .any((endpoint) => endpoint.kind == 'hosted')
                        ? 'Secure hosted connection'
                        : 'Direct connection',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MausMark extends StatelessWidget {
  const _MausMark();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Eye(color: colors.onPrimaryContainer),
            const SizedBox(width: 14),
            _Eye(color: colors.onPrimaryContainer),
          ],
        ),
      ),
    );
  }
}

class _Eye extends StatelessWidget {
  const _Eye({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 18,
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
    );
  }
}
