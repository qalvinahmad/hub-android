import 'package:material_ui/material_ui.dart';

import 'hub_session.dart';
import 'theme.dart';

/// Follows one project: build, download, install.
class SessionPage extends StatelessWidget {
  const SessionPage({super.key, required this.session, required this.onClose});

  final HubSession session;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            final (title, detail, color) = _describe();
            final action = _action();
            final log = switch (session.phase) {
              Phase.buildFailed || Phase.installFailed => session.error,
              _ => null,
            };
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _linkText(),
                          style: TextStyle(
                            color: session.linkState == LinkState.live
                                ? HubColors.green
                                : HubColors.amber,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onClose,
                        child: const Text('Pindai lagi'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  Text(
                    session.project,
                    style: text.headlineMedium?.merge(monoStyle),
                  ),
                  const SizedBox(height: 24),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      title,
                      style: text.titleLarge?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    style: text.bodyMedium?.copyWith(color: HubColors.dim),
                  ),
                  const SizedBox(height: 20),
                  if (_busy)
                    LinearProgressIndicator(
                      value: session.phase == Phase.downloading
                          ? session.progress
                          : null,
                      color: HubColors.periwinkle,
                      backgroundColor: HubColors.line,
                    ),
                  Expanded(
                    child: log == null
                        ? const SizedBox.shrink()
                        : SingleChildScrollView(
                            child: SelectableText(
                              log,
                              style: monoStyle.copyWith(
                                fontSize: 12,
                                height: 1.5,
                                color: HubColors.dim,
                              ),
                            ),
                          ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Buka aplikasi setelah terpasang'),
                    value: session.openAfterInstall,
                    onChanged: session.setOpenAfterInstall,
                  ),
                  if (action != null) ...[
                    const SizedBox(height: 8),
                    FilledButton(onPressed: action.$2, child: Text(action.$1)),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  bool get _busy => switch (session.phase) {
    Phase.building || Phase.downloading || Phase.installing => true,
    _ => false,
  };

  String _linkText() => switch (session.linkState) {
    LinkState.connecting => 'Menghubungkan…',
    LinkState.live => 'Terhubung ke komputer',
    LinkState.lost => 'Terputus, mencoba lagi…',
    LinkState.ended => 'Sesi berakhir',
  };

  (String, String, Color) _describe() {
    final build = 'Build #${session.build}';
    return switch (session.phase) {
      Phase.waiting => (
        'Menunggu build pertama',
        'Komputer sedang menyiapkan aplikasi.',
        HubColors.text,
      ),
      Phase.building => (
        'Sedang di-build',
        'Build baru terpasang sendiri begitu selesai.',
        HubColors.text,
      ),
      Phase.buildFailed => (
        'Build gagal',
        'Perbaiki kodenya lalu simpan. hub akan mencoba lagi.',
        HubColors.red,
      ),
      Phase.downloading => (
        'Mengunduh',
        session.progress == null
            ? build
            : '$build, ${(session.progress! * 100).round()}%',
        HubColors.text,
      ),
      Phase.needsInstallPermission => (
        'Izinkan pemasangan',
        'Android perlu izin sekali agar hub boleh memasang aplikasi. '
            'Opsi developer tidak diperlukan.',
        HubColors.amber,
      ),
      Phase.installing => ('Memasang', build, HubColors.text),
      Phase.confirming => (
        'Konfirmasi pemasangan',
        'Ketuk Instal pada dialog Android.',
        HubColors.amber,
      ),
      Phase.installed => (
        '$build terpasang',
        'Simpan perubahan kode di komputer untuk mengirim build berikutnya.',
        HubColors.green,
      ),
      Phase.installFailed => (
        '$build belum terpasang',
        'Coba pasang lagi.',
        HubColors.red,
      ),
      Phase.conflict => (
        'Bentrok dengan versi lama',
        'Aplikasi ini sudah terpasang dengan kunci lain. Hapus dulu, lalu '
            'pasang ulang. Data aplikasinya ikut terhapus.',
        HubColors.red,
      ),
    };
  }

  (String, VoidCallback)? _action() => switch (session.phase) {
    Phase.needsInstallPermission => (
      'Buka izin pemasangan',
      session.native.openInstallSettings,
    ),
    Phase.installFailed || Phase.confirming => ('Pasang lagi', session.install),
    Phase.conflict => ('Hapus versi lama', session.removeOldApp),
    Phase.installed when session.package != null => (
      'Buka aplikasi',
      () => session.native.launch(session.package!),
    ),
    _ => null,
  };
}
