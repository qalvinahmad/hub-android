# Hub for Android documentation

The phone app for Flutter Hub and Hub for macOS. It opens its scanner by itself when hub starts on your computer, then installs your Flutter builds over Wi-Fi or turns Wireless debugging back on for a Mac you have already paired.

## Contents

- [Try it](#try-it)
- [Features](#features)
- [Platforms and technology](#platforms-and-technology)
- [Source code](#source-code)

## Try it

- To install it yourself, follow the steps in the [README](../README.md).
- Watch the [promo video](../assets/demo.mp4).
- See the screenshots in the [README](../README.md).

## Features

- Scan the QR code from hub run once; every new build is downloaded and installed
- Uses Android's normal installer, with no developer options needed
- Opens the scanner by itself when hub or Hub for macOS starts on the same Wi-Fi (needs hub 0.2.0 or Hub for macOS 0.3.0, both coming)
- Leaves a notification when the phone is locked
- Turns Wireless debugging on when you scan the Mac's QR code, after a one-time grant
- Accepts only addresses on a local network
- Announcements never contain the token or pairing password
- Interface in Indonesian

## Platforms and technology

| | |
|---|---|
| Version | 1.1.0 |
| Category | Developer Tools |
| Platforms | Android |
| Built with | Flutter, Dart, Kotlin, mobile_scanner, WebSocket, UDP discovery, PackageInstaller |

## Source code

The source code is in this repository. [How it works](../README.md#how-it-works) explains the main steps.

Changes are listed in the [changelog](../CHANGELOG.md).
