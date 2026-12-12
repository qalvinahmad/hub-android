import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'hub_link.dart';
import 'native.dart';
import 'theme.dart';

/// The first screen: a live camera, and what the app sees on the Wi-Fi.
class ScanPage extends StatefulWidget {
  const ScanPage({
    super.key,
    required this.desktops,
    required this.status,
    required this.connecting,
    required this.onLink,
    required this.onAdbCode,
    required this.onOpenAdb,
    required this.onInvalid,
    required this.onAutoOpenChanged,
    required this.onAllowOverlay,
    required this.onOpenAppSettings,
  });

  final List<Desktop> desktops;
  final DeviceStatus status;
  final bool connecting;
  final ValueChanged<HubLink> onLink;

  /// The QR code of Hub for macOS was scanned.
  final VoidCallback onAdbCode;
  final VoidCallback onOpenAdb;
  final VoidCallback onInvalid;
  final ValueChanged<bool> onAutoOpenChanged;
  final VoidCallback onAllowOverlay;
  final VoidCallback onOpenAppSettings;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  String? _lastCode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_camera.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _lastCode = null;
        // Also retries after the camera permission was granted in Settings.
        // While the permission dialog is open the first start is still busy.
        if (!_camera.value.isStarting) unawaited(_camera.start());
      case AppLifecycleState.paused:
        unawaited(_camera.stop());
      case _:
        break;
    }
  }

  void _onDetect(BarcodeCapture capture) {
    // Ignore codes while another page covers the scanner.
    if (widget.connecting || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    final code = capture.barcodes.firstOrNull?.rawValue;
    // The camera reports the same code many times; react to it once.
    if (code == null || code == _lastCode) return;
    _lastCode = code;
    _open(code);
    Timer(const Duration(seconds: 4), () => _lastCode = null);
  }

  void _open(String text) {
    if (isAdbPairingCode(text)) {
      widget.onAdbCode();
      return;
    }
    final link = HubLink.tryParse(text);
    link == null ? widget.onInvalid() : widget.onLink(link);
  }

  Future<void> _typeAddress() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _AddressDialog(),
    );
    if (text != null && text.isNotEmpty) _open(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _camera,
                  onDetect: _onDetect,
                  errorBuilder: (_, error) => _CameraError(
                    denied:
                        error.errorCode ==
                        MobileScannerErrorCode.permissionDenied,
                    onOpenSettings: widget.onOpenAppSettings,
                  ),
                  placeholderBuilder: (_) =>
                      const ColoredBox(color: HubColors.ink),
                ),
                ValueListenableBuilder(
                  valueListenable: _camera,
                  builder: (_, state, child) =>
                      state.isRunning ? child! : const SizedBox.shrink(),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 248,
                      child: CustomPaint(
                        painter: _FramePainter(
                          ready: widget.desktops.isNotEmpty,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.connecting)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
          _Panel(
            desktops: widget.desktops,
            status: widget.status,
            onTypeAddress: _typeAddress,
            onOpenAdb: widget.onOpenAdb,
            onAutoOpenChanged: widget.onAutoOpenChanged,
            onAllowOverlay: widget.onAllowOverlay,
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.desktops,
    required this.status,
    required this.onTypeAddress,
    required this.onOpenAdb,
    required this.onAutoOpenChanged,
    required this.onAllowOverlay,
  });

  final List<Desktop> desktops;
  final DeviceStatus status;
  final VoidCallback onTypeAddress;
  final VoidCallback onOpenAdb;
  final ValueChanged<bool> onAutoOpenChanged;
  final VoidCallback onAllowOverlay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ready = desktops.isNotEmpty;
    final String title;
    final String detail;
    if (desktops.length > 1) {
      title = '${desktops.length} desktop siap';
      detail = desktops.map((d) => d.adb ? d.computer : d.project).join(', ');
    } else if (ready && desktops.first.adb) {
      title = '${desktops.first.computer} siap dipindai';
      detail = 'Arahkan kamera ke kode QR di jendela Hub di Mac.';
    } else if (ready) {
      title = '${desktops.first.project} siap dipindai';
      detail =
          'Arahkan kamera ke kode QR di terminal ${desktops.first.computer}.';
    } else {
      title = 'Menunggu desktop';
      detail =
          'Jalankan hub run atau buka Hub di Mac yang satu Wi-Fi dengan '
          'ponsel ini.';
    }
    final needsOverlay = status.autoOpen && !status.canOpenFromBackground;

    return Material(
      color: HubColors.ink,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: ready ? HubColors.green : HubColors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: text.bodyMedium?.copyWith(color: HubColors.dim),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: HubColors.line),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Buka otomatis'),
                subtitle: Text(
                  needsOverlay
                      ? 'Perlu satu izin: tampil di atas aplikasi lain.'
                      : 'Pemindai muncul sendiri saat hub dibuka di komputer.',
                  style: TextStyle(
                    color: needsOverlay ? HubColors.amber : HubColors.dim,
                  ),
                ),
                value: status.autoOpen,
                onChanged: onAutoOpenChanged,
              ),
              Wrap(
                spacing: 8,
                children: [
                  if (needsOverlay)
                    TextButton(
                      onPressed: onAllowOverlay,
                      child: const Text('Beri izin'),
                    ),
                  TextButton(
                    onPressed: onTypeAddress,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text('Ketik alamat'),
                  ),
                  TextButton(
                    onPressed: onOpenAdb,
                    child: const Text('Debugging Wi-Fi'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddressDialog extends StatefulWidget {
  const _AddressDialog();

  @override
  State<_AddressDialog> createState() => _AddressDialogState();
}

class _AddressDialogState extends State<_AddressDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _text.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: HubColors.raised,
      title: const Text('Ketik alamat'),
      content: TextField(
        controller: _text,
        autofocus: true,
        autocorrect: false,
        keyboardType: TextInputType.url,
        style: monoStyle,
        decoration: const InputDecoration(
          labelText: 'Alamat di bawah kode QR',
          hintText: 'http://192.168.1.10:8787/?t=…',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(onPressed: _submit, child: const Text('Hubungkan')),
      ],
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.denied, required this.onOpenSettings});

  final bool denied;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: HubColors.raised,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                denied
                    ? 'Kamera diperlukan untuk memindai kode QR.'
                    : 'Kamera tidak bisa dibuka. Tutup aplikasi lain yang '
                          'memakainya, atau ketik alamatnya di bawah.',
                textAlign: TextAlign.center,
              ),
              if (denied) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onOpenSettings,
                  child: const Text('Izinkan kamera'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Four corners shaped like the finder marks of a QR code.
class _FramePainter extends CustomPainter {
  const _FramePainter({required this.ready});

  final bool ready;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ready ? HubColors.green : Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    const arm = 36.0;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, arm)
      ..lineTo(0, 0)
      ..lineTo(arm, 0)
      ..moveTo(w - arm, 0)
      ..lineTo(w, 0)
      ..lineTo(w, arm)
      ..moveTo(w, h - arm)
      ..lineTo(w, h)
      ..lineTo(w - arm, h)
      ..moveTo(arm, h)
      ..lineTo(0, h)
      ..lineTo(0, h - arm);
    // A dark edge keeps the frame visible on a bright picture.
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = HubColors.ink.withValues(alpha: 0.6)
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.square
          ..style = PaintingStyle.stroke,
      )
      ..drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.ready != ready;
}
