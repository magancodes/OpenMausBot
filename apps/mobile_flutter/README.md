# Maus for Android

A standalone Flutter AI chat app inspired by Grok's mobile interaction model.
It talks directly to the provider selected on first launch; OpenMausBot desktop
or another computer is not required.

[Download the Android preview APK](https://github.com/magancodes/OpenMausBot/releases/download/android-preview/OpenMausBot.apk)

## Features

- Direct streaming chat with xAI, OpenAI, Anthropic, OpenRouter, Groq, Mistral,
  DeepSeek, or another OpenAI-compatible HTTPS API
- Editable model and custom provider address
- API key and bounded chat history encrypted by Android secure storage
- Local new-chat and provider settings
- Light and dark Material 3 themes

The API key is sent only to the configured provider. It is never sent to an
OpenMausBot computer or stored in the repository.

## Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

Build an installable preview APK with:

```sh
flutter build apk --debug
```

The rolling GitHub preview is intended for sideload testing. A Play Store
release requires a project-owned Android signing key.
