import 'package:flutter/material.dart';

import 'provider_profile.dart';

class ProviderSetupScreen extends StatefulWidget {
  const ProviderSetupScreen({
    required this.onSaved,
    this.initialProfile,
    this.onCancel,
    this.onForget,
    super.key,
  });

  final ProviderProfile? initialProfile;
  final ValueChanged<ProviderProfile> onSaved;
  final VoidCallback? onCancel;
  final VoidCallback? onForget;

  @override
  State<ProviderSetupScreen> createState() => _ProviderSetupScreenState();
}

class _ProviderSetupScreenState extends State<ProviderSetupScreen> {
  late String _providerId;
  late final TextEditingController _key;
  late final TextEditingController _baseUrl;
  late final TextEditingController _model;
  bool _showKey = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialProfile;
    _providerId = initial?.providerId ?? 'xai';
    final preset = providerById(_providerId);
    _key = TextEditingController(text: initial?.apiKey ?? '');
    _baseUrl = TextEditingController(text: initial?.baseUrl ?? preset.baseUrl);
    _model = TextEditingController(text: initial?.model ?? preset.model);
  }

  void _selectProvider(String? id) {
    if (id == null) return;
    final preset = providerById(id);
    setState(() {
      _providerId = id;
      _baseUrl.text = preset.baseUrl;
      _model.text = preset.model;
      _error = null;
    });
  }

  void _save() {
    final apiKey = _key.text.trim();
    final baseUrl = _baseUrl.text.trim();
    final model = _model.text.trim();
    final uri = Uri.tryParse(baseUrl);
    if (apiKey.isEmpty) {
      setState(() => _error = 'Enter your API key.');
      return;
    }
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      setState(() => _error = 'Enter a secure HTTPS API address.');
      return;
    }
    if (model.isEmpty) {
      setState(() => _error = 'Enter a model name.');
      return;
    }
    widget.onSaved(ProviderProfile(
      providerId: _providerId,
      apiKey: apiKey,
      baseUrl: baseUrl,
      model: model,
    ));
  }

  @override
  void dispose() {
    _key.dispose();
    _baseUrl.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final editing = widget.initialProfile != null;
    return Scaffold(
      appBar: editing
          ? AppBar(
              leading: widget.onCancel == null
                  ? null
                  : IconButton(
                      onPressed: widget.onCancel,
                      icon: const Icon(Icons.close_rounded),
                    ),
              title: const Text('AI provider'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!editing) ...[
                    Icon(Icons.auto_awesome_rounded,
                        size: 56, color: colors.primary),
                    const SizedBox(height: 24),
                    Text(
                      'Chat with your model',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Choose a provider and add your own API key. No computer or OpenMausBot server is required.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.4,
                          ),
                    ),
                    const SizedBox(height: 28),
                  ],
                  InputDecorator(
                    key: const Key('provider'),
                    decoration: const InputDecoration(labelText: 'Provider'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _providerId,
                        isExpanded: true,
                        items: [
                          for (final provider in providerPresets)
                            DropdownMenuItem(
                              value: provider.id,
                              child: Text(provider.label),
                            ),
                        ],
                        onChanged: _selectProvider,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('api-key'),
                    controller: _key,
                    obscureText: !_showKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'API key',
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _showKey = !_showKey),
                        icon: Icon(_showKey
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('model'),
                    controller: _model,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: 'Model'),
                  ),
                  if (providerById(_providerId).custom) ...[
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('base-url'),
                      controller: _baseUrl,
                      autocorrect: false,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'OpenAI-compatible API address',
                        hintText: 'https://example.com/v1',
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      key: const Key('setup-error'),
                      style: TextStyle(color: colors.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('save-provider'),
                    onPressed: _save,
                    child: Text(editing ? 'Save' : 'Start chatting'),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Your key is encrypted by Android and sent only to the provider you selected.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                  if (editing && widget.onForget != null) ...[
                    const SizedBox(height: 20),
                    TextButton(
                      onPressed: widget.onForget,
                      child: const Text('Forget key and chats'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
