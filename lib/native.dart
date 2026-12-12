import 'package:flutter/services.dart';

/// A computer on this Wi-Fi that is running `hub run` or Hub for macOS.
class Desktop {
  const Desktop({
    required this.session,
    required this.project,
    required this.computer,
    this.adb = false,
  });

  factory Desktop.fromMap(Map<Object?, Object?> map) => Desktop(
    session: map['session'] as String? ?? '',
    project: map['project'] as String? ?? '',
    computer: map['computer'] as String? ?? '',
    adb: map['adb'] == true,
  );

  final String session;
  final String project;
  final String computer;

  /// True for Hub for macOS, which pairs ADB instead of serving a build.
  final bool adb;
}

sealed class NativeEvent {
  const NativeEvent();
}

class DesktopsChanged extends NativeEvent {
  const DesktopsChanged(this.desktops);
  final List<Desktop> desktops;
}

enum InstallStatus { confirm, success, cancelled, conflict, failed }

class InstallChanged extends NativeEvent {
  const InstallChanged(this.status, {this.package, this.message});
  final InstallStatus status;
  final String? package;
  final String? message;
}

/// What Android currently allows this app to do.
class DeviceStatus {
  const DeviceStatus({
    this.autoOpen = false,
    this.canOpenFromBackground = false,
    this.canInstall = false,
    this.notifications = false,
  });

  factory DeviceStatus.fromMap(Map<Object?, Object?> map) => DeviceStatus(
    autoOpen: map['autoOpen'] == true,
    canOpenFromBackground: map['canOpenFromBackground'] == true,
    canInstall: map['canInstall'] == true,
    notifications: map['notifications'] == true,
  );

  final bool autoOpen;
  final bool canOpenFromBackground;
  final bool canInstall;
  final bool notifications;
}

/// State of Android's Wireless debugging.
class AdbStatus {
  const AdbStatus({
    this.supported = true,
    this.developerOptions = false,
    this.enabled = false,
    this.canToggle = false,
  });

  factory AdbStatus.fromMap(Map<Object?, Object?> map) => AdbStatus(
    supported: map['supported'] == true,
    developerOptions: map['developerOptions'] == true,
    enabled: map['enabled'] == true,
    canToggle: map['canToggle'] == true,
  );

  /// Wireless debugging exists since Android 11.
  final bool supported;
  final bool developerOptions;
  final bool enabled;

  /// A paired computer allowed this app to flip the switch.
  final bool canToggle;
}

/// The Kotlin side of the app.
class Native {
  const Native();

  static const _channel = MethodChannel('hub/native');
  static const _events = EventChannel('hub/events');

  Stream<NativeEvent> get events => _events.receiveBroadcastStream().map((
    event,
  ) {
    final map = event as Map<Object?, Object?>;
    if (map['type'] == 'desktops') {
      return DesktopsChanged([
        for (final item in map['desktops']! as List<Object?>)
          Desktop.fromMap(item! as Map<Object?, Object?>),
      ]);
    }
    return InstallChanged(
      InstallStatus.values.asNameMap()[map['status']] ?? InstallStatus.failed,
      package: map['package'] as String?,
      message: map['message'] as String?,
    );
  });

  Future<DeviceStatus> status() => _status('status');

  Future<DeviceStatus> setAutoOpen(bool enabled) =>
      _status('setAutoOpen', enabled);

  Future<DeviceStatus> _status(String method, [Object? argument]) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      method,
      argument,
    );
    return DeviceStatus.fromMap(map ?? const {});
  }

  /// Address of the session in use, kept across restarts of the app.
  Future<String?> lastLink() => _channel.invokeMethod<String>('lastLink');
  Future<void> setLastLink(String? link) =>
      _channel.invokeMethod('setLastLink', link);

  Future<AdbStatus> adbStatus() async => AdbStatus.fromMap(
    await _channel.invokeMapMethod<Object?, Object?>('adbStatus') ?? const {},
  );
  Future<AdbStatus> setWirelessDebugging(bool enabled) async =>
      AdbStatus.fromMap(
        await _channel.invokeMapMethod<Object?, Object?>(
              'setWirelessDebugging',
              enabled,
            ) ??
            const {},
      );
  Future<void> openDeveloperSettings() =>
      _channel.invokeMethod('openDeveloperSettings');
  Future<void> openDeviceInfo() => _channel.invokeMethod('openDeviceInfo');

  Future<void> requestNotifications() =>
      _channel.invokeMethod('requestNotifications');
  Future<void> openOverlaySettings() =>
      _channel.invokeMethod('openOverlaySettings');
  Future<void> openInstallSettings() =>
      _channel.invokeMethod('openInstallSettings');
  Future<void> openAppSettings() => _channel.invokeMethod('openAppSettings');

  Future<void> install(String path) => _channel.invokeMethod('install', path);
  Future<void> uninstall(String package) =>
      _channel.invokeMethod('uninstall', package);

  /// Returns false when the app has no screen to open.
  Future<bool> launch(String package) async =>
      await _channel.invokeMethod<bool>('launch', package) ?? false;
}
