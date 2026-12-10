import 'dart:convert';

enum ProviderProtocol { openAi, anthropic }

class ProviderPreset {
  const ProviderPreset({
    required this.id,
    required this.label,
    required this.baseUrl,
    required this.model,
    this.protocol = ProviderProtocol.openAi,
    this.custom = false,
  });

  final String id;
  final String label;
  final String baseUrl;
  final String model;
  final ProviderProtocol protocol;
  final bool custom;
}

const providerPresets = <ProviderPreset>[
  ProviderPreset(
    id: 'xai',
    label: 'xAI (Grok)',
    baseUrl: 'https://api.x.ai/v1',
    model: 'grok-4.7',
  ),
  ProviderPreset(
    id: 'openai',
    label: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    model: 'gpt-5-mini',
  ),
  ProviderPreset(
    id: 'anthropic',
    label: 'Anthropic',
    baseUrl: 'https://api.anthropic.com/v1',
    model: 'claude-sonnet-4-6',
    protocol: ProviderProtocol.anthropic,
  ),
  ProviderPreset(
    id: 'openrouter',
    label: 'OpenRouter',
    baseUrl: 'https://openrouter.ai/api/v1',
    model: 'openrouter/auto',
  ),
  ProviderPreset(
    id: 'groq',
    label: 'Groq',
    baseUrl: 'https://api.groq.com/openai/v1',
    model: 'llama-3.3-70b-versatile',
  ),
  ProviderPreset(
    id: 'mistral',
    label: 'Mistral',
    baseUrl: 'https://api.mistral.ai/v1',
    model: 'mistral-large-latest',
  ),
  ProviderPreset(
    id: 'deepseek',
    label: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    model: 'deepseek-chat',
  ),
  ProviderPreset(
    id: 'custom',
    label: 'Other compatible API',
    baseUrl: '',
    model: '',
    custom: true,
  ),
];

ProviderPreset providerById(String id) => providerPresets.firstWhere(
      (provider) => provider.id == id,
      orElse: () => providerPresets.last,
    );

class ProviderProfile {
  const ProviderProfile({
    required this.providerId,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
  });

  final String providerId;
  final String apiKey;
  final String baseUrl;
  final String model;

  ProviderProtocol get protocol => providerById(providerId).protocol;

  String encode() => jsonEncode({
        'providerId': providerId,
        'apiKey': apiKey,
        'baseUrl': baseUrl,
        'model': model,
      });

  static ProviderProfile decode(String value) {
    final json = jsonDecode(value) as Map<String, dynamic>;
    return ProviderProfile(
      providerId: json['providerId'] as String,
      apiKey: json['apiKey'] as String,
      baseUrl: json['baseUrl'] as String,
      model: json['model'] as String,
    );
  }
}

class DirectMessage {
  const DirectMessage({
    required this.role,
    required this.text,
    required this.at,
  });

  final String role;
  final String text;
  final DateTime at;

  Map<String, Object> toJson() => {
        'role': role,
        'text': text,
        'at': at.toUtc().toIso8601String(),
      };

  static DirectMessage fromJson(Map<String, dynamic> json) => DirectMessage(
        role: json['role'] as String,
        text: json['text'] as String,
        at: DateTime.parse(json['at'] as String),
      );
}
