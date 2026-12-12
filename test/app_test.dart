import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hub_companion/adb_page.dart';
import 'package:hub_companion/main.dart';
import 'package:hub_companion/native.dart';
import 'package:material_ui/material_ui.dart';

class FakeNative extends Native {
  final controller = StreamController<NativeEvent>.broadcast();
  bool autoOpen = false;
  int overlayRequests = 0;

  @override
  Stream<NativeEvent> get events => controller.stream;
  @override
  Future<DeviceStatus> status() async => DeviceStatus(autoOpen: autoOpen);
  @override
  Future<DeviceStatus> setAutoOpen(bool enabled) {
    autoOpen = enabled;
    return status();
  }

  AdbStatus adb = const AdbStatus();
  @override
  Future<AdbStatus> adbStatus() async => adb;
  @override
  Future<AdbStatus> setWirelessDebugging(bool enabled) async => adb = AdbStatus(
    developerOptions: true,
    canToggle: true,
    enabled: enabled,
  );

  @override
  Future<String?> lastLink() async => null;
  @override
  Future<void> requestNotifications() async {}
  @override
  Future<void> openOverlaySettings() async => overlayRequests++;
}

void main() {
  testWidgets('shows a desktop as soon as it is found', (tester) async {
    final native = FakeNative();
    await tester.pumpWidget(HubApp(native: native));
    expect(find.text('Menunggu desktop'), findsOneWidget);

    native.controller.add(
      const DesktopsChanged([
        Desktop(session: 's', project: 'my_app', computer: 'mac'),
      ]),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('my_app siap dipindai'), findsOneWidget);
  });

  testWidgets('turning on auto-open asks for the one permission', (
    tester,
  ) async {
    final native = FakeNative();
    await tester.pumpWidget(HubApp(native: native));
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();
    expect(native.autoOpen, isTrue);
    expect(native.overlayRequests, 1);
    expect(find.text('Beri izin'), findsOneWidget);
  });

  Future<void> openAdb(WidgetTester tester, FakeNative native, bool scanned) {
    return tester.pumpWidget(
      MaterialApp(
        home: AdbPage(native: native, scanned: scanned),
      ),
    );
  }

  testWidgets('scanning the Mac turns debugging on once allowed', (
    tester,
  ) async {
    final native = FakeNative()
      ..adb = const AdbStatus(developerOptions: true, canToggle: true);
    await openAdb(tester, native, true);
    await tester.pump(const Duration(seconds: 2));
    expect(native.adb.enabled, isTrue);
    await tester.pump();
    expect(find.text('Debugging Wi-Fi aktif'), findsOneWidget);
  });

  testWidgets('opening the page does not turn debugging on', (tester) async {
    final native = FakeNative()
      ..adb = const AdbStatus(developerOptions: true, canToggle: true);
    await openAdb(tester, native, false);
    await tester.pump(const Duration(seconds: 2));
    expect(native.adb.enabled, isFalse);
  });

  testWidgets('explains the first pairing', (tester) async {
    final native = FakeNative();
    await openAdb(tester, native, true);
    await tester.pump();
    expect(find.text('Buka Tentang ponsel'), findsOneWidget);
    expect(native.adb.enabled, isFalse);
  });
}
