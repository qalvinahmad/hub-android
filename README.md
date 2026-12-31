<p align="center"><img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="96" alt="Hub for Android icon" /></p>

# hub for Android

The phone app for [hub](https://github.com/qalvinahmad/hub) and [Hub for macOS](https://github.com/qalvinahmad/hub-macos). It opens its scanner by itself when hub starts on your computer, then installs your Flutter builds or reconnects Wireless debugging.

<p>
  <a href="https://buymeacoffee.com/alvinahmad"><b>☕ Buy me a coffee</b></a>
</p>

<p>
  <img src="docs/scanner.png" width="240" alt="Scanner with a Mac ready to scan">
  <img src="docs/debugging.png" width="240" alt="Wireless debugging turned on from the app">
</p>

## Previews

| | |
|---|---|
| ![Scan the QR code](assets/previews/preview-1.png) | ![A build being downloaded](assets/previews/preview-2.png) |
| ![Build installed](assets/previews/preview-3.png) | ![A failed build with its error](assets/previews/preview-4.png) |
| ![Permission to install](assets/previews/preview-5.png) | ![Wireless debugging](assets/previews/preview-6.png) |

The first and last pictures come from Android. The others show the app's real screens, drawn in a test with sample data.

[Watch the demo video](assets/demo.mp4)

## The hub projects

| Project | Runs on | What it does |
| --- | --- | --- |
| [hub](https://github.com/qalvinahmad/hub) | Terminal | `hub run` builds a Flutter app and serves it over Wi-Fi; `hub mirror` and `hub mcp` show phones and let agents use them |
| [hub-macos](https://github.com/qalvinahmad/hub-macos) | Mac | Pairs a phone with ADB over Wi-Fi, shows its logs and screen, and connects agents |
| **hub-android** | Phone | Scans the QR code of both |

## What it does

**With `hub run`: no developer options.** Scan the QR code once. Every build is downloaded and installed through Android's normal installer, and opened afterwards. Save a file and the next build follows.

**With Hub for macOS: ADB over Wi-Fi.** Android requires the first pairing to be done from Developer options; no app can skip that. After it, allow this app once from the Mac and it turns Wireless debugging on by itself when you scan the Mac's QR code.

**Opens by itself.** With **Buka otomatis** on, the scanner appears when either one starts on the same Wi-Fi. If the phone is locked you get a notification, and the scanner opens after you unlock.

The app's interface is in Indonesian.

## Requirements

- Android 7 or later; Android 11 or later for Wireless debugging
- Phone and computer on the same Wi-Fi
- For opening by itself: hub 0.2.0 or Hub for macOS 0.3.0, or later. With older versions, open the app yourself and scan.

## Install

Build the APK with Flutter (Dart 3.14 or later):

```bash
git clone https://github.com/qalvinahmad/hub-android
cd hub-android
flutter build apk --release
```

Copy `build/app/outputs/flutter-apk/app-release.apk` to the phone and open it. Then, in the app:

1. Allow the camera.
2. Turn on **Buka otomatis** and allow "Display over other apps". Android requires it before an app may open itself.
3. On the first build, allow hub to install apps.

## Wireless debugging without Settings

1. Pair the phone once: **Developer options → Wireless debugging → Pair device with QR code**, then scan the code in Hub for macOS.
2. In Hub for macOS, open **Devices** and click the phone icon next to your phone. Or run:

   ```bash
   adb shell pm grant io.github.qalvinahmad.hub_companion android.permission.WRITE_SECURE_SETTINGS
   ```

3. From now on, scan the Mac's QR code with this app. The first time on a network, Android asks whether to allow it.

That permission lets the app change protected system settings. It uses it only for the Wireless debugging switch, and only when you scan or tap. Uninstall the app to take it back.

## Mirroring and agents

Once Wireless debugging is on, the computer can show and control this phone, and an agent such as Claude Code can use it: tap, type, take screenshots, record the screen and copy photos. This runs over ADB from the computer, so the phone app needs no extra permission.

- On a Mac, open the **Agents** tab in Hub for macOS 0.3.0 or later.
- Elsewhere, use [`hub mirror` and `hub mcp`](https://github.com/qalvinahmad/hub#mirror-and-control-phones) from hub 0.2.0 or later.

Nothing can use the phone until you approve it on the computer. To cut the connection from the phone, turn off **Debugging Wi-Fi** in this app or in Developer options.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| The app does not open by itself | Check that **Buka otomatis** is on and "Display over other apps" is allowed. Xiaomi, Oppo and Vivo also need autostart and "open new windows while running in the background". Guest Wi-Fi often blocks messages between devices. |
| "Bentrok dengan versi lama" (conflict) | The installed app was signed with another key. Remove it and install again; its data is lost. |
| `pm grant` fails on Xiaomi | Turn on "USB debugging (Security settings)" in Developer options. |
| Every update asks for confirmation | Android 11 and older always ask. Newer versions can skip it for apps installed by hub. |

## How it works

Both desktop apps announce themselves every two seconds on UDP port 8788. The announcement holds the computer and project name, never the token or pairing password, so getting a build or pairing still needs the QR code. A foreground service listens for it and opens the scanner once per session.

## Tech stack

Flutter · Dart · Kotlin · mobile_scanner · WebSocket · UDP discovery · PackageInstaller

## Documentation

- [Documentation](docs/README.md): features, platforms and how to try it
- [Changelog](CHANGELOG.md): what changed and when

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

**Code owner:** [@qalvinahmad](https://github.com/qalvinahmad), who reviews every pull request ([CODEOWNERS](.github/CODEOWNERS)).

## Support

If hub saves you time, you can [buy me a coffee](https://buymeacoffee.com/alvinahmad).

## License

[MIT](LICENSE)
