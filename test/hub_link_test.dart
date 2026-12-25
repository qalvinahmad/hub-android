import 'package:flutter_test/flutter_test.dart';
import 'package:hub_companion/hub_link.dart';

void main() {
  test('recognises the QR code of Hub for macOS', () {
    const code = 'WIFI:T:ADB;S:hub-abcd2345;P:abcdefghjk;;';
    expect(isAdbPairingCode(code), isTrue);
    expect(HubLink.tryParse(code), isNull);
    expect(isAdbPairingCode('WIFI:T:WPA;S:home;P:secret;;'), isFalse);
  });

  test('reads the address hub prints', () {
    final link = HubLink.tryParse('http://192.168.1.10:8787/?t=Xk2-_a')!;
    expect(link.host, '192.168.1.10');
    expect(link.port, 8787);
    expect(
      link.session.toString(),
      'http://192.168.1.10:8787/session?t=Xk2-_a',
    );
    expect(link.socket.toString(), 'ws://192.168.1.10:8787/ws?t=Xk2-_a');
  });

  test('accepts local networks and local names', () {
    for (final host in [
      '10.0.2.2',
      '172.20.10.2',
      '100.70.1.1',
      'mac.local',
      'mac',
    ]) {
      expect(
        HubLink.tryParse('http://$host:8787/?t=a'),
        isNotNull,
        reason: host,
      );
    }
  });

  test('refuses everything else', () {
    for (final text in [
      'halo',
      'https://example.com/?t=a',
      'http://example.com/?t=a',
      'http://8.8.8.8:8787/?t=a',
      'http://134744072:8787/?t=a',
      'http://0x08080808:8787/?t=a',
      'http://172.32.0.1:8787/?t=a',
      'http://192.168.1.10:8787/',
      'http://192.168.1.10:8787/app.apk?t=a',
    ]) {
      expect(HubLink.tryParse(text), isNull, reason: text);
    }
  });
}
