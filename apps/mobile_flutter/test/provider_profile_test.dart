import 'package:flutter_test/flutter_test.dart';
import 'package:openmausbot_mobile/standalone/provider_profile.dart';

void main() {
  test('round trips a direct provider profile', () {
    const profile = ProviderProfile(
      providerId: 'custom',
      apiKey: 'secret',
      baseUrl: 'https://models.example/v1',
      model: 'my-model',
    );

    final decoded = ProviderProfile.decode(profile.encode());

    expect(decoded.providerId, profile.providerId);
    expect(decoded.apiKey, profile.apiKey);
    expect(decoded.baseUrl, profile.baseUrl);
    expect(decoded.model, profile.model);
    expect(decoded.protocol, ProviderProtocol.openAi);
  });

  test('uses Anthropic messages protocol only for Anthropic', () {
    const profile = ProviderProfile(
      providerId: 'anthropic',
      apiKey: 'secret',
      baseUrl: 'https://api.anthropic.com/v1',
      model: 'claude-sonnet-4-6',
    );

    expect(profile.protocol, ProviderProtocol.anthropic);
    expect(providerById('missing').custom, isTrue);
  });
}
