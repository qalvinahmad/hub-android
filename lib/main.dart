import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'adb_page.dart';
import 'hub_link.dart';
import 'hub_session.dart';
import 'native.dart';
import 'scan_page.dart';
import 'session_page.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const HubApp());
}

class HubApp extends StatelessWidget {
  const HubApp({super.key, this.native = const Native()});

  final Native native;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'hub',
      debugShowCheckedModeBanner: false,
      theme: hubTheme(),
      home: HubHome(native: native),
    );
  }
}

/// Shows the scanner until a QR code is read, then the session.
class HubHome extends StatefulWidget {
  const HubHome({super.key, required this.native});

  final Native native;

  @override
  State<HubHome> createState() => _HubHomeState();
}

class _HubHomeState extends State<HubHome> with WidgetsBindingObserver {
  late final StreamSubscription<NativeEvent> _events;
  List<Desktop> _desktops = const [];
  DeviceStatus _status = const DeviceStatus();
  HubSession? _session;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _events = widget.native.events.listen(_onEvent);
    _refreshStatus();
    _restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _events.cancel();
    _session?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshStatus();
  }

  /// Runs on start and whenever the user comes back from a system screen.
  Future<void> _refreshStatus() async {
    final status = await widget.native.status();
    if (!mounted) return;
    setState(() => _status = status);
    final session = _session;
    if (status.canInstall && session?.phase == Phase.needsInstallPermission) {
      await session!.install();
    }
  }

  void _onEvent(NativeEvent event) {
    switch (event) {
      case DesktopsChanged(:final desktops):
        setState(() => _desktops = desktops);
        _leaveStaleSession();
      case InstallChanged():
        _session?.onInstall(event);
    }
  }

  /// Returns to the scanner when the connected desktop is gone and a new
  /// `hub run` is waiting to be scanned.
  void _leaveStaleSession() {
    final session = _session;
    if (session == null || session.linkState == LinkState.live) return;
    if (session.linkState == LinkState.connecting) return;
    final hasNew = _desktops.any(
      (d) => !d.adb && d.session != session.sessionId,
    );
    final stillThere = _desktops.any((d) => d.session == session.sessionId);
    if (session.linkState == LinkState.ended || (hasNew && !stillThere)) {
      _closeSession();
    }
  }

  /// Goes back to the session that was open when the app was last closed, if
  /// the desktop is still running it. The scanner stays usable meanwhile.
  Future<void> _restore() async {
    final text = await widget.native.lastLink();
    final link = text == null ? null : HubLink.tryParse(text);
    if (link == null) return;
    final session = HubSession(link, widget.native);
    try {
      await session.open();
    } on HubException {
      session.dispose();
      return;
    }
    if (!mounted || _connecting || _session != null) {
      session.dispose();
      return;
    }
    _show(session);
  }

  void _show(HubSession session) {
    session.addListener(_leaveStaleSession);
    setState(() => _session = session);
    unawaited(widget.native.setLastLink(session.link.page.toString()));
  }

  Future<void> _connect(HubLink link) async {
    if (_connecting || _session != null) return;
    setState(() => _connecting = true);
    final session = HubSession(link, widget.native);
    try {
      await session.open();
      if (!mounted) {
        session.dispose();
        return;
      }
      unawaited(HapticFeedback.mediumImpact());
      _show(session);
    } on HubException catch (e) {
      session.dispose();
      _showMessage(e.message);
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  void _closeSession() {
    final session = _session;
    if (session == null) return;
    setState(() => _session = null);
    unawaited(widget.native.setLastLink(null));
    // The session may be notifying us right now, so dispose of it afterwards.
    scheduleMicrotask(session.dispose);
  }

  void _openAdb({bool scanned = false}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdbPage(native: widget.native, scanned: scanned),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setAutoOpen(bool enabled) async {
    if (enabled) await widget.native.requestNotifications();
    final status = await widget.native.setAutoOpen(enabled);
    if (!mounted) return;
    setState(() => _status = status);
    if (enabled && !status.canOpenFromBackground) {
      await widget.native.openOverlaySettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return PopScope(
      canPop: session == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSession();
      },
      child: session == null
          ? ScanPage(
              desktops: _desktops,
              status: _status,
              connecting: _connecting,
              onLink: _connect,
              onAdbCode: () => _openAdb(scanned: true),
              onOpenAdb: _openAdb,
              onInvalid: () => _showMessage('Ini bukan kode QR dari hub.'),
              onAutoOpenChanged: _setAutoOpen,
              onAllowOverlay: widget.native.openOverlaySettings,
              onOpenAppSettings: widget.native.openAppSettings,
            )
          : SessionPage(session: session, onClose: _closeSession),
    );
  }
}
