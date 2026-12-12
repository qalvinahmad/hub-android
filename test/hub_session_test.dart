import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hub_companion/hub_link.dart';
import 'package:hub_companion/hub_session.dart';
import 'package:hub_companion/native.dart';

class FakeNative extends Native {
  FakeNative({this.canInstall = true});
  bool canInstall;
  final installed = <String>[];
  final launched = <String>[];

  @override
  Future<DeviceStatus> status() async => DeviceStatus(canInstall: canInstall);
  @override
  Future<void> install(String path) async =>
      installed.add(File(path).readAsStringSync());
  @override
  Future<bool> launch(String package) async {
    launched.add(package);
    return true;
  }
}

/// Speaks the same protocol as `hub run`.
class FakeHub {
  late HttpServer server;
  String token = 'secret';
  final sockets = <WebSocket>[];
  Map<String, Object?> state = {'status': 'building'};

  Future<void> start([int port = 0]) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    server.listen((request) async {
      if (request.uri.queryParameters['t'] != token) {
        request.response.statusCode = 403;
        await request.response.close();
        return;
      }
      switch (request.uri.path) {
        case '/ws':
          final socket = await WebSocketTransformer.upgrade(request);
          sockets.add(socket);
          socket.add(jsonEncode(state));
        case '/app.apk':
          request.response.write('apk${state['build']}');
          await request.response.close();
        case '/session':
          request.response.write(
            jsonEncode({'project': 'my_app', 'session': 's1'}),
          );
          await request.response.close();
      }
    });
  }

  void send(Map<String, Object?> value) {
    state = value;
    for (final socket in sockets) {
      socket.add(jsonEncode(value));
    }
  }

  HubLink link([String? t]) =>
      HubLink(host: '127.0.0.1', port: server.port, token: t ?? token);
}

Future<void> until(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue);
}

void main() {
  late FakeHub hub;
  setUp(() async => (hub = FakeHub()).start());
  tearDown(() => hub.server.close(force: true));

  test('installs each new build and opens it', () async {
    final native = FakeNative();
    final session = HubSession(hub.link(), native, launchDelay: Duration.zero);
    await session.open();
    expect(session.project, 'my_app');
    await until(() => session.phase == Phase.building);

    hub.send({'status': 'ready', 'build': 1});
    await until(() => native.installed.length == 1);
    session.onInstall(
      const InstallChanged(InstallStatus.success, package: 'com.my.app'),
    );
    expect(session.phase, Phase.installed);
    await until(() => native.launched.length == 1);
    expect(native.launched, ['com.my.app']);

    hub.send({'status': 'ready', 'build': 2});
    await until(() => native.installed.length == 2);
    expect(native.installed, ['apk1', 'apk2']);
    session.dispose();
  });

  test('waits for the install permission, then continues', () async {
    hub.state = {'status': 'ready', 'build': 1};
    final native = FakeNative(canInstall: false);
    final session = HubSession(hub.link(), native);
    await session.open();
    await until(() => session.phase == Phase.needsInstallPermission);
    expect(native.installed, isEmpty);
    native.canInstall = true;
    await session.install();
    expect(native.installed, ['apk1']);
    session.dispose();
  });

  test('reports an old QR code', () async {
    final session = HubSession(hub.link('old'), FakeNative());
    await expectLater(
      session.open(),
      throwsA(isA<HubException>().having((e) => e.expired, 'expired', true)),
    );
    session.dispose();
  });

  test('ends when the desktop restarts with a new token', () async {
    final session = HubSession(
      hub.link(),
      FakeNative(),
      retryDelay: const Duration(milliseconds: 20),
    );
    await session.open();
    await until(() => session.linkState == LinkState.live);
    hub.token = 'new';
    for (final socket in hub.sockets) {
      await socket.close();
    }
    await until(() => session.linkState == LinkState.ended);
    session.dispose();
  });
}
