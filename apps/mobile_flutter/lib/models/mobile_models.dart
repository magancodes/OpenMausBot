class BotSummary {
  const BotSummary({
    required this.id,
    required this.threadId,
    required this.name,
    required this.title,
    required this.description,
    required this.color,
    required this.unread,
    required this.busy,
    required this.messages,
    required this.tasks,
    this.modelName,
  });

  final String id;
  final String threadId;
  final String name;
  final String title;
  final String description;
  final String color;
  final bool unread;
  final bool busy;
  final String? modelName;
  final List<ChatMessage> messages;
  final List<BotThread> tasks;

  BotSummary copyWith({
    String? threadId,
    bool? unread,
    bool? busy,
    List<ChatMessage>? messages,
    List<BotThread>? tasks,
  }) {
    return BotSummary(
      id: id,
      threadId: threadId ?? this.threadId,
      name: name,
      title: title,
      description: description,
      color: color,
      unread: unread ?? this.unread,
      busy: busy ?? this.busy,
      messages: messages ?? this.messages,
      tasks: tasks ?? this.tasks,
      modelName: modelName,
    );
  }

  static BotSummary? fromJson(Map<dynamic, dynamic> value) {
    final id = value['id'];
    final name = value['name'];
    final threadId = value['threadId'];
    if (id is! String || name is! String || threadId is! String) return null;
    final model = value['modelSelection'];
    return BotSummary(
      id: id,
      threadId: threadId,
      name: name,
      title: value['title'] is String ? value['title'] as String : '',
      description:
          value['description'] is String ? value['description'] as String : '',
      color: value['color'] is String ? value['color'] as String : 'silver',
      unread: value['unread'] == true,
      busy: value['busy'] == true || value['activity'] == 'working',
      modelName: model is Map && model['model'] is String
          ? model['model'] as String
          : null,
      messages: _list(value['messages'], ChatMessage.fromJson),
      tasks: _list(value['tasks'], BotThread.fromJson),
    );
  }
}

class BotThread {
  const BotThread({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.unread,
  });

  final String id;
  final String title;
  final int createdAt;
  final bool unread;

  static BotThread? fromJson(Map<dynamic, dynamic> value) {
    final id = value['threadId'];
    if (id is! String) return null;
    return BotThread(
      id: id,
      title: value['title'] is String && (value['title'] as String).isNotEmpty
          ? value['title'] as String
          : 'Conversation',
      createdAt: _integer(value['createdAt']),
      unread: value['unread'] == true,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.kind,
    required this.text,
    required this.at,
    this.sendId,
    this.itemId,
    this.pending = false,
    this.failed = false,
  });

  final String id;
  final String role;
  final String kind;
  final String text;
  final int at;
  final String? sendId;
  final String? itemId;
  final bool pending;
  final bool failed;

  ChatMessage copyWith({String? text, bool? pending, bool? failed}) {
    return ChatMessage(
      id: id,
      role: role,
      kind: kind,
      text: text ?? this.text,
      at: at,
      sendId: sendId,
      itemId: itemId,
      pending: pending ?? this.pending,
      failed: failed ?? this.failed,
    );
  }

  static ChatMessage? fromJson(Map<dynamic, dynamic> value) {
    final id = value['id'];
    final role = value['role'];
    final kind = value['kind'];
    if (id is! String || role is! String || kind is! String) return null;
    final fallback = switch (kind) {
      'activity' => _toolLabel(value),
      'options' => 'This bot needs your answer.',
      'secret' => 'This bot requested a secure value.',
      'signin' => 'This bot needs you to sign in.',
      'routine.run' => 'Automation update',
      _ => '',
    };
    return ChatMessage(
      id: id,
      role: role,
      kind: kind,
      text: value['text'] is String ? value['text'] as String : fallback,
      at: _integer(value['at']),
      sendId: value['sendId'] is String ? value['sendId'] as String : null,
      itemId: value['itemId'] is String ? value['itemId'] as String : null,
    );
  }

  static String _toolLabel(Map<dynamic, dynamic> value) {
    final tool = value['tool'];
    if (tool is! Map) return 'Worked on a step';
    final label = tool['label'] ?? tool['name'];
    return label is String && label.isNotEmpty ? label : 'Worked on a step';
  }
}

class RoutineSummary {
  const RoutineSummary({
    required this.id,
    required this.botId,
    required this.name,
    required this.prompt,
    required this.enabled,
    required this.nextRunAt,
    required this.updatedAt,
  });

  final String id;
  final String botId;
  final String name;
  final String prompt;
  final bool enabled;
  final int? nextRunAt;
  final int updatedAt;

  RoutineSummary copyWith({bool? enabled}) => RoutineSummary(
        id: id,
        botId: botId,
        name: name,
        prompt: prompt,
        enabled: enabled ?? this.enabled,
        nextRunAt: nextRunAt,
        updatedAt: updatedAt,
      );

  static RoutineSummary? fromJson(Map<dynamic, dynamic> value) {
    final id = value['id'];
    final botId = value['botId'];
    final name = value['name'];
    if (id is! String || botId is! String || name is! String) return null;
    return RoutineSummary(
      id: id,
      botId: botId,
      name: name,
      prompt: value['prompt'] is String ? value['prompt'] as String : '',
      enabled: value['enabled'] == true,
      nextRunAt: value['nextRunAt'] is num
          ? (value['nextRunAt'] as num).toInt()
          : null,
      updatedAt: _integer(value['updatedAt']),
    );
  }
}

class AppConnector {
  const AppConnector({
    required this.slug,
    required this.label,
    required this.blurb,
    required this.connected,
    required this.pending,
    required this.accounts,
  });

  final String slug;
  final String label;
  final String blurb;
  final bool connected;
  final bool pending;
  final List<ConnectorAccount> accounts;

  AppConnector copyWith({bool? connected, bool? pending}) => AppConnector(
        slug: slug,
        label: label,
        blurb: blurb,
        connected: connected ?? this.connected,
        pending: pending ?? this.pending,
        accounts: accounts,
      );
}

class ConnectorAccount {
  const ConnectorAccount({required this.id, required this.label});

  final String id;
  final String label;
}

class ComputerRow {
  const ComputerRow({
    required this.botId,
    required this.kind,
    required this.name,
    required this.state,
    this.threadId,
  });

  final String botId;
  final String? threadId;
  final String kind;
  final String? name;
  final String state;

  static ComputerRow? fromJson(Map<dynamic, dynamic> value) {
    final botId = value['botId'];
    final kind = value['kind'];
    final state = value['state'];
    if (botId is! String || kind is! String || state is! String) return null;
    return ComputerRow(
      botId: botId,
      kind: kind,
      name: value['name'] is String ? value['name'] as String : null,
      state: state,
      threadId:
          value['threadId'] is String ? value['threadId'] as String : null,
    );
  }
}

class ProviderSpec {
  const ProviderSpec({
    required this.id,
    required this.label,
    required this.placeholder,
    required this.help,
    this.testable = true,
    this.anthropic = false,
  });

  final String id;
  final String label;
  final String placeholder;
  final Uri help;
  final bool testable;
  final bool anthropic;

  Map<String, Object?> patch(String value, {required bool firstKey}) => {
        id: {
          'key': value,
          if (anthropic && firstKey && value.isNotEmpty)
            'everyClaudeBot': false,
        },
      };
}

final providerSpecs = <ProviderSpec>[
  ProviderSpec(
    id: 'openai',
    label: 'OpenAI',
    placeholder: 'sk-…',
    help: Uri(scheme: 'https', host: 'platform.openai.com', path: '/api-keys'),
  ),
  ProviderSpec(
    id: 'anthropic',
    label: 'Anthropic',
    placeholder: 'sk-ant-…',
    help: Uri(
      scheme: 'https',
      host: 'console.anthropic.com',
      path: '/settings/keys',
    ),
    anthropic: true,
  ),
  ProviderSpec(
    id: 'xai',
    label: 'xAI',
    placeholder: 'xai-…',
    help: Uri(scheme: 'https', host: 'console.x.ai'),
  ),
  ProviderSpec(
    id: 'openrouter',
    label: 'OpenRouter',
    placeholder: 'sk-or-v1-…',
    help: Uri(scheme: 'https', host: 'openrouter.ai', path: '/keys'),
  ),
  ProviderSpec(
    id: 'mistral',
    label: 'Mistral',
    placeholder: 'Paste your Mistral key',
    help: Uri(scheme: 'https', host: 'console.mistral.ai', path: '/api-keys'),
  ),
  ProviderSpec(
    id: 'minimax',
    label: 'MiniMax',
    placeholder: 'Paste your MiniMax key',
    help: Uri(scheme: 'https', host: 'platform.minimax.io', path: '/api-key'),
    testable: false,
  ),
  ProviderSpec(
    id: 'cerebras',
    label: 'Cerebras',
    placeholder: 'csk-…',
    help: Uri(scheme: 'https', host: 'cloud.cerebras.ai'),
  ),
  ProviderSpec(
    id: 'groq',
    label: 'Groq',
    placeholder: 'gsk_…',
    help: Uri(scheme: 'https', host: 'console.groq.com', path: '/keys'),
  ),
  ProviderSpec(
    id: 'greenference',
    label: 'Greenference',
    placeholder: 'Paste your Greenference key',
    help: Uri(
      scheme: 'https',
      host: 'greenference.com',
      path: '/dashboard/tokens',
    ),
  ),
  ProviderSpec(
    id: 'modelgo',
    label: 'ModelGo',
    placeholder: 'Paste your ModelGo key',
    help: Uri(scheme: 'https', host: 'modelgo.li'),
  ),
  ProviderSpec(
    id: 'meta',
    label: 'Meta',
    placeholder: 'LLM|…',
    help: Uri(
      scheme: 'https',
      host: 'dev.meta.ai',
      path: '/docs/authentication',
    ),
  ),
  ProviderSpec(
    id: 'deepseek',
    label: 'DeepSeek',
    placeholder: 'sk-…',
    help:
        Uri(scheme: 'https', host: 'platform.deepseek.com', path: '/api_keys'),
    testable: false,
  ),
];

List<T> _list<T>(Object? value, T? Function(Map<dynamic, dynamic>) parse) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map(parse)
      .whereType<T>()
      .toList(growable: false);
}

int _integer(Object? value) => value is num ? value.toInt() : 0;
