import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';

import 'hub_link.dart';
import 'native.dart';

enum LinkState { connecting, live, lost, ended }

enum Phase {
  waiting,
  building,
  buildFailed,
  downloading,
  needsInstallPermission,
  installing,
  confirming,
  installed,
  installFailed,
  conflict,
}

/// One connection to `hub run`: follows its builds and installs each one.
class HubSession extends ChangeNotifier {
  HubSession(
    this.link,
    this.native, {
    this.retryDelay = const Duration(seconds: 2),
    this.launchDelay = const Duration(seconds: 1),
  });

  final HubLink link;
  final Native native;
  final Duration retryDelay;

  /// Android force-stops the old version just after it reports success, which
  /// would also close an app opened right away.
  final Duration launchDelay;

  LinkState linkState = LinkState.connecting;
  Phase phase = Phase.waiting;
  String project = '';

  /// Session id the desktop announces; null for hub versions before 0.2.0.
  String? sessionId;

  /// Newest build the desktop has ready.
  int build = 0;

  /// Download progress from 0 to 1, or null when the size is unknown.
  double? progress;
  String? error;
  String? package;

  /// Open the app on the phone after each install.
  bool openAfterInstall = true;

  int _handledBuild = 0;
  bool _working = false;
  bool _disposed = false;
  IOWebSocketChannel? _socket;
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 5);

  /// Reads the project's details. Throws a [HubException] when the desktop
  /// cannot be reached or the QR code is from an older session.
  Future<void> open() async {
    await _readSession();
    unawaited(_follow());
  }

  Future<void> _readSession() async {
    final HttpClientResponse response;
    final String body;
    try {
      final request = await _http.getUrl(link.session);
      response = await request.close().timeout(const Duration(seconds: 8));
      body = await utf8.decodeStream(response);
    } on Exception {
      throw const HubException(
        'Komputer tidak terjangkau. Pastikan ponsel dan komputer di Wi-Fi yang sama.',
      );
    }
    if (response.statusCode == HttpStatus.forbidden) {
      throw const HubException(
        'Kode QR ini sudah kedaluwarsa. Pindai kode yang terbaru di terminal.',
        expired: true,
      );
    }
    try {
      final json = jsonDecode(body) as Map<String, Object?>;
      project = json['project']! as String;
      sessionId = json['session'] as String?;
    } on Object {
      throw const HubException('Alamat ini bukan milik hub.');
    }
  }

  Future<void> _follow() async {
    while (!_disposed) {
      try {
        final socket = IOWebSocketChannel.connect(
          link.socket,
          connectTimeout: const Duration(seconds: 5),
          pingInterval: const Duration(seconds: 5),
        );
        _socket = socket;
        await socket.ready;
        if (_disposed) {
          await socket.sink.close();
          return;
        }
        linkState = LinkState.live;
        _notify();
        await for (final message in socket.stream) {
          _onState(jsonDecode(message as String) as Map<String, Object?>);
        }
      } on Exception catch (e) {
        debugPrint('hub socket: $e');
      }
      if (_disposed) return;
      linkState = LinkState.lost;
      _notify();
      await Future<void>.delayed(retryDelay);
      if (_disposed) return;
      try {
        await _readSession();
      } on HubException catch (e) {
        if (e.expired) {
          linkState = LinkState.ended;
          _notify();
          return;
        }
      }
    }
  }

  void _onState(Map<String, Object?> state) {
    switch (state['status']) {
      case 'building':
        if (!_working) phase = Phase.building;
      case 'failed':
        if (!_working) phase = Phase.buildFailed;
        error = state['message'] as String?;
      case 'ready':
        build = (state['build'] as num?)?.toInt() ?? build + 1;
        if (build != _handledBuild) unawaited(install());
    }
    _notify();
  }

  /// Downloads and installs the newest build. Builds that arrive meanwhile
  /// are picked up right after.
  Future<void> install() async {
    if (_working || build == 0) return;
    _working = true;
    error = null;
    try {
      if (!(await native.status()).canInstall) {
        phase = Phase.needsInstallPermission;
        return;
      }
      final target = build;
      _handledBuild = target;
      phase = Phase.downloading;
      progress = null;
      _notify();
      final apk = await _download();
      if (_disposed) return;
      phase = Phase.installing;
      _notify();
      await native.install(apk.path);
      await apk.delete();
    } on Object catch (e) {
      phase = Phase.installFailed;
      error = e is HubException ? e.message : '$e';
    } finally {
      _working = false;
      _notify();
    }
    if (!_disposed && build != _handledBuild && phase != Phase.installFailed) {
      unawaited(install());
    }
  }

  Future<File> _download() async {
    final request = await _http.getUrl(link.apk);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HubException('Unduhan gagal (HTTP ${response.statusCode}).');
    }
    final file = File('${Directory.systemTemp.path}/hub-build.apk');
    final sink = file.openWrite();
    final total = response.contentLength;
    var received = 0;
    var shown = 0;
    try {
      await for (final chunk in response) {
        if (_disposed) throw const HubException('Dibatalkan.');
        sink.add(chunk);
        received += chunk.length;
        final percent = total > 0 ? received * 100 ~/ total : 0;
        if (percent != shown) {
          shown = percent;
          progress = received / total;
          _notify();
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return file;
  }

  /// Handles a result from Android's package installer.
  void onInstall(InstallChanged event) {
    package = event.package ?? package;
    switch (event.status) {
      case InstallStatus.confirm:
        phase = Phase.confirming;
      case InstallStatus.success:
        phase = Phase.installed;
        if (openAfterInstall && package != null) {
          Timer(launchDelay, () {
            if (!_disposed) unawaited(native.launch(package!));
          });
        }
      case InstallStatus.cancelled:
        phase = Phase.installFailed;
        error = 'Pemasangan dibatalkan.';
      case InstallStatus.conflict:
        phase = Phase.conflict;
      case InstallStatus.failed:
        phase = Phase.installFailed;
        error = event.message ?? 'Android menolak pemasangan ini.';
    }
    _notify();
  }

  /// Asks Android to remove the app that blocks this install.
  Future<void> removeOldApp() async {
    final name = package;
    if (name == null) return;
    await native.uninstall(name);
    phase = Phase.installFailed;
    error = 'Setelah versi lama dihapus, ketuk "Pasang lagi".';
    _notify();
  }

  void setOpenAfterInstall(bool value) {
    openAfterInstall = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_socket?.sink.close());
    _http.close(force: true);
    super.dispose();
  }
}

class HubException implements Exception {
  const HubException(this.message, {this.expired = false});
  final String message;
  final bool expired;

  @override
  String toString() => message;
}
