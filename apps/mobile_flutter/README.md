# OpenMausBot for Android

A Flutter companion for an OpenMausBot Cloud or self-hosted workspace. It
provides a Grok-style mobile chat experience while keeping OpenMausBot's own
identity and server contracts.

[Download the Android preview APK](https://github.com/magancodes/OpenMausBot/releases/download/android-preview/OpenMausBot.apk)

## Features

- Secure pairing with a hosted OpenMausBot companion
- Bot creation, thread switching, live streaming chat, and interruption
- Automation creation, scheduling, pausing, and manual runs
- App connection and account disconnection
- Computer status
- Provider key setup, validation, replacement, and removal
- Encrypted local storage for the paired device credential

Provider keys are sent only to the paired OpenMausBot server and are stored in
its encrypted key store. The phone does not persist provider keys.

## Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

Build an installable debug APK with:

```sh
flutter build apk --debug
```

Direct LAN pairing is not enabled yet because the repository's end-to-end
phone transport has not been ported to Dart. The app deliberately refuses to
send a device credential over plain HTTP. A signed Play Store release also
requires a project-specific Android signing key.
