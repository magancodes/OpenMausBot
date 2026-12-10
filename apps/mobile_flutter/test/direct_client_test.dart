import 'package:flutter_test/flutter_test.dart';
import 'package:openmausbot_mobile/standalone/direct_client.dart';
import 'package:openmausbot_mobile/standalone/provider_profile.dart';

void main() {
  test('builds an OpenAI-compatible streaming request', () {
    const profile = ProviderProfile(
      providerId: 'xai',
      apiKey: 'secret',
      baseUrl: 'https://api.x.ai/v1',
      model: 'grok-4.7',
    );
    final body = providerRequestBody(profile, [
      DirectMessage(role: 'user', text: 'Hello', at: DateTime(2026)),
    ]);

    expect(body['model'], 'grok-4.7');
    expect(body['stream'], isTrue);
    expect(body.containsKey('max_tokens'), isFalse);
    expect(
      parseProviderDelta(
        ProviderProtocol.openAi,
        '{"choices":[{"delta":{"content":"Hi"}}]}',
      ),
      'Hi',
    );
  });

  test('builds and parses an Anthropic streaming request', () {
    const profile = ProviderProfile(
      providerId: 'anthropic',
      apiKey: 'secret',
      baseUrl: 'https://api.anthropic.com/v1',
      model: 'claude-sonnet-4-6',
    );
    final body = providerRequestBody(profile, const []);

    expect(body['max_tokens'], 4096);
    expect(
      parseProviderDelta(
        ProviderProtocol.anthropic,
        '{"type":"content_block_delta","delta":{"text":"Hello"}}',
      ),
      'Hello',
    );
  });
}
