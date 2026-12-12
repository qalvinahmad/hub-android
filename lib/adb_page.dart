import 'package:material_ui/material_ui.dart';

import 'native.dart';
import 'theme.dart';

/// Connects the phone to Hub for macOS through Wireless debugging.
class AdbPage extends StatefulWidget {
  const AdbPage({super.key, required this.native, this.scanned = false});

  final Native native;

  /// Opened by scanning the Mac's QR code, so turn debugging on right away
  /// when this app is allowed to.
  final bool scanned;

  @override
  State<AdbPage> createState() => _AdbPageState();
}

class _AdbPageState extends State<AdbPage> with WidgetsBindingObserver {
  AdbStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _start() async {
    final status = await widget.native.adbStatus();
    if (widget.scanned && status.canToggle && !status.enabled) {
      await _toggle(true);
    } else if (mounted) {
      setState(() => _status = status);
    }
  }

  Future<void> _refresh() async {
    final status = await widget.native.adbStatus();
    if (mounted) setState(() => _status = status);
  }

  Future<void> _toggle(bool enabled) async {
    final status = await widget.native.setWirelessDebugging(enabled);
    if (mounted) setState(() => _status = status);
    // Android may switch it back off, or ask about this Wi-Fi first.
    await Future<void>.delayed(const Duration(seconds: 1));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: HubColors.ink,
        title: const Text('Hub untuk macOS'),
      ),
      body: SafeArea(
        child: status == null
            ? const SizedBox.shrink()
            : ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: _content(status),
              ),
      ),
    );
  }

  List<Widget> _content(AdbStatus status) {
    if (!status.supported) {
      return const [
        _Heading(
          'Perlu Android 11',
          'Debugging lewat Wi-Fi tidak tersedia di ponsel ini. Gunakan hub run '
              'untuk memasang build tanpa debugging.',
          color: HubColors.amber,
        ),
      ];
    }
    if (status.canToggle) {
      return [
        _Heading(
          status.enabled ? 'Debugging Wi-Fi aktif' : 'Debugging Wi-Fi mati',
          status.enabled
              ? 'Mac yang sudah dipasangkan tersambung sendiri dalam beberapa '
                    'detik. Matikan lagi setelah selesai.'
              : 'Nyalakan agar Mac yang sudah dipasangkan bisa tersambung. Bila '
                    'Android bertanya, pilih "Selalu izinkan di jaringan ini".',
          color: status.enabled ? HubColors.green : HubColors.text,
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Debugging Wi-Fi'),
          value: status.enabled,
          onChanged: _toggle,
        ),
        const Divider(height: 32, color: HubColors.line),
        const Text(
          'Mac baru tetap harus dipasangkan sekali dari pengaturan Android.',
          style: TextStyle(color: HubColors.dim),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: widget.native.openDeveloperSettings,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: const Text('Pasangkan Mac baru'),
          ),
        ),
      ];
    }
    return [
      const _Heading(
        'Pasangkan sekali',
        'Android hanya mengizinkan komputer baru dipasangkan dari '
            'pengaturannya sendiri. Setelah ini, cukup pindai atau ketuk di '
            'aplikasi hub.',
      ),
      const SizedBox(height: 24),
      if (!status.developerOptions) ...[
        const _Step(
          1,
          'Ketuk "Nomor build" 7 kali sampai opsi developer aktif. Di sebagian '
          'ponsel letaknya di dalam "Informasi software" atau "Versi".',
        ),
        FilledButton(
          onPressed: widget.native.openDeviceInfo,
          child: const Text('Buka Tentang ponsel'),
        ),
      ] else ...[
        const _Step(
          1,
          'Buka "Debugging nirkabel", nyalakan, lalu pilih "Sambungkan '
          'perangkat dengan kode QR" dan pindai kode di Mac.',
        ),
        const _Step(
          2,
          'Di Hub untuk macOS, buka tab Devices dan klik ikon ponsel di sebelah '
          'perangkat ini. Aplikasi hub lalu boleh menyalakan debugging sendiri.',
        ),
        FilledButton(
          onPressed: widget.native.openDeveloperSettings,
          child: const Text('Buka opsi developer'),
        ),
      ],
      const SizedBox(height: 24),
      const Text(
        'Hanya ingin memasang aplikasi Flutter? Pakai hub run di terminal: '
        'tidak perlu opsi developer sama sekali.',
        style: TextStyle(color: HubColors.dim),
      ),
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.detail, {this.color = HubColors.text});

  final String title;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: text.headlineSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(detail, style: text.bodyMedium?.copyWith(color: HubColors.dim)),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$number',
              style: monoStyle.copyWith(color: HubColors.periwinkle),
            ),
          ),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
