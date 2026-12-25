import 'dart:io';

/// True for the QR code of Hub for macOS, `WIFI:T:ADB;S:<name>;P:<password>;;`,
/// which asks for Wireless debugging instead of holding an address.
bool isAdbPairingCode(String text) => text.trim().startsWith('WIFI:T:ADB;');

/// The address inside the QR code `hub run` prints:
/// `http://<host>:<port>/?t=<token>`.
class HubLink {
  const HubLink({required this.host, required this.port, required this.token});

  final String host;
  final int port;
  final String token;

  /// Returns null when [text] is not a hub QR code on a local network.
  static HubLink? tryParse(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || uri.scheme != 'http' || uri.host.isEmpty) return null;
    if (uri.path.isNotEmpty && uri.path != '/') return null;
    final token = uri.queryParameters['t'];
    if (token == null || token.isEmpty) return null;
    if (!_isLocal(uri.host)) return null;
    return HubLink(host: uri.host, port: uri.port, token: token);
  }

  /// hub only serves the local network. Refusing other hosts keeps a stray
  /// QR code from offering an APK from the internet.
  static bool _isLocal(String host) {
    final address = InternetAddress.tryParse(host);
    if (address == null) {
      // Android also reads 134744072 and 0x08080808 as 8.8.8.8.
      if (RegExp(
        r'^(0x[0-9a-f]*|[0-9]+)$',
        caseSensitive: false,
      ).hasMatch(host)) {
        return false;
      }
      return !host.contains('.') || host.endsWith('.local');
    }
    if (address.isLoopback || address.isLinkLocal) return true;
    final b = address.rawAddress;
    if (address.type == InternetAddressType.IPv6) return b[0] & 0xfe == 0xfc;
    return b[0] == 10 ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
        (b[0] == 192 && b[1] == 168) ||
        (b[0] == 100 && b[1] >= 64 && b[1] <= 127); // VPNs such as Tailscale
  }

  Uri _uri(String scheme, String path) => Uri(
    scheme: scheme,
    host: host,
    port: port,
    path: path,
    queryParameters: {'t': token},
  );

  /// The address as printed in the QR code.
  Uri get page => _uri('http', '/');
  Uri get session => _uri('http', '/session');
  Uri get socket => _uri('ws', '/ws');
  Uri get apk => _uri('http', '/app.apk');
}
