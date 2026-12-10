import 'package:flutter_test/flutter_test.dart';
import 'package:openmausbot_mobile/models/mobile_models.dart';

void main() {
  test('parses a bot with conversations and transcript messages', () {
    final bot = BotSummary.fromJson({
      'id': 'scout',
      'threadId': 'thread-1',
      'name': 'Scout',
      'title': 'Research',
      'description': 'Finds useful sources',
      'color': 'green',
      'unread': true,
      'busy': true,
      'modelSelection': {'instanceId': 'openai', 'model': 'gpt-5'},
      'tasks': [
        {'threadId': 'thread-1', 'title': 'Launch', 'createdAt': 10},
      ],
      'messages': [
        {
          'id': 'm1',
          'role': 'user',
          'kind': 'text',
          'text': 'Hello',
          'at': 11,
          'sendId': 'send-1',
        },
        {
          'id': 'm2',
          'role': 'bot',
          'kind': 'activity',
          'tool': {'label': 'Searched the web'},
          'at': 12,
        },
      ],
    });

    expect(bot?.modelName, 'gpt-5');
    expect(bot?.tasks.single.title, 'Launch');
    expect(bot?.messages.first.sendId, 'send-1');
    expect(bot?.messages.last.text, 'Searched the web');
    expect(bot?.busy, isTrue);
  });

  test('provider patches use only the selected credential slot', () {
    final openai = providerSpecs.firstWhere((item) => item.id == 'openai');
    final anthropic =
        providerSpecs.firstWhere((item) => item.id == 'anthropic');

    expect(openai.patch('sk-test', firstKey: true), {
      'openai': {'key': 'sk-test'},
    });
    expect(anthropic.patch('sk-ant-test', firstKey: true), {
      'anthropic': {'key': 'sk-ant-test', 'everyClaudeBot': false},
    });
    expect(anthropic.patch('', firstKey: false), {
      'anthropic': {'key': ''},
    });
  });
}
