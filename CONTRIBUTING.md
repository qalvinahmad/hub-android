# Contributing to hub for Android

Thanks for helping. Reports from real phones are the most useful contribution, because every brand limits background apps differently. Open an issue even if you are not sure it is a bug.

## Reporting a bug

[Open an issue](https://github.com/qalvinahmad/hub-android/issues/new) with:

- phone model and Android version
- version of the app, and of [hub](https://github.com/qalvinahmad/hub) or [Hub for macOS](https://github.com/qalvinahmad/hub-macos)
- what you expected and what happened

Do not post the address under the QR code while `hub run` is running: it holds the session token.

## Working on the code

You need Flutter with Dart 3.14 or later and the Android SDK (platform 37).

```bash
git clone https://github.com/<you>/hub-android
cd hub-android
flutter pub get
flutter run
```

Before opening a pull request:

```bash
dart format lib test
flutter analyze
flutter test
```

In the pull request, describe what changed and how you tested it (phone, Android version).

## Project layout

| Path | What it holds |
| --- | --- |
| `lib/scan_page.dart` | Camera and desktop status |
| `lib/hub_session.dart` | Connection to `hub run`: builds, download, install |
| `lib/adb_page.dart` | Wireless debugging with Hub for macOS |
| `lib/native.dart` | Dart side of the Kotlin code |
| `android/app/src/main/kotlin/` | Discovery, background service, installer, Wireless debugging |

## Changing the protocol

The app shares two formats with the desktop projects, so change them together:

- **Announcement**, UDP port 8788, JSON: `app` (`"hub"`), `session`, `computer`, and `project` from `hub run` or `kind: "adb"` from Hub for macOS. It must never contain a token or password.
- **QR code**: `http://<host>:<port>/?t=<token>` from `hub run`, `WIFI:T:ADB;S:<name>;P:<password>;;` from Hub for macOS.

## Review

[@qalvinahmad](https://github.com/qalvinahmad) is the code owner ([CODEOWNERS](.github/CODEOWNERS)) and reviews every pull request.
