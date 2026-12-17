import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/connectivity_service.dart';
import '../core/document_scanner_service.dart';
import '../core/driver_route.dart';
import '../core/driver_spb.dart';
import '../core/spb_upload_queue.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'document_scanner_screen.dart';

/// Supir SPB tab: semua rute yang diberikan koordinator bulan ini, dipisah
/// menjadi SPB yang buktinya sudah ada dan yang belum ada. Slot yang kosong
/// bisa langsung dipindai lalu diunggah dari sini.
class SpbScreen extends StatefulWidget {
  const SpbScreen({super.key});

  @override
  State<SpbScreen> createState() => _SpbScreenState();
}

class _SpbScreenState extends State<SpbScreen>
    with ConnectionRecovery<SpbScreen> {
  List<DriverSpbRoute> _routes = const <DriverSpbRoute>[];
  bool _loading = true;
  String? _error;
  String? _busy;
  int _queueSyncedSeen = 0;

  @override
  void initState() {
    super.initState();
    _queueSyncedSeen = SpbUploadQueue.instance.syncedCount;
    SpbUploadQueue.instance.addListener(_onQueue);
    _load();
  }

  @override
  void dispose() {
    SpbUploadQueue.instance.removeListener(_onQueue);
    super.dispose();
  }

  /// Antrean berubah: segarkan chip slot; muat ulang setelah tersinkron.
  void _onQueue() {
    if (!mounted) return;
    final int synced = SpbUploadQueue.instance.syncedCount;
    setState(() {});
    if (synced != _queueSyncedSeen) {
      _queueSyncedSeen = synced;
      _load();
    }
  }

  /// Sinyal pulih: daftar SPB langsung dimuat ulang.
  @override
  void onConnectionRestored() {
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<DriverSpbRoute> routes = await fetchDriverSpbRoutes();
      if (!mounted) return;
      setState(() {
        _routes = routes;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Daftar SPB tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  Future<void> _upload(DriverSpbRoute route, String slot) async {
    if (_busy != null) return;
    if (SpbUploadQueue.instance.isPending(route.id, slot)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bukti SPB sudah dipindai dan menunggu sinyal. Akan diunggah '
            'otomatis saat online.',
          ),
        ),
      );
      return;
    }
    final bool done = slot == 'load' ? route.spbLoad : route.spbUnload;
    if (done) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            slot == 'load'
                ? 'SPB muat sudah diunggah dan tidak bisa diganti.'
                : 'SPB bongkar sudah diunggah dan tidak bisa diganti.',
          ),
        ),
      );
      return;
    }
    final ScannedDocument? document = await Navigator.of(context)
        .push<ScannedDocument>(
          MaterialPageRoute<ScannedDocument>(
            builder: (_) => const DocumentScannerScreen(returnOnCapture: true),
          ),
        );
    if (document == null || !mounted) return;
    final String? path = document.previewPath;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hasil pindai tidak tersedia. Coba lagi.'),
        ),
      );
      return;
    }

    setState(() => _busy = '${route.id}:$slot');
    try {
      await uploadDriverSpb(matrixId: route.id, slot: slot, filePath: path);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            slot == 'load' ? 'SPB muat terunggah.' : 'SPB bongkar terunggah.',
          ),
        ),
      );
    } on ApiException catch (error) {
      // Tanpa sinyal / server sibuk: simpan ke antrean, unggah otomatis.
      if (error.statusCode == null || error.statusCode! >= 500) {
        final bool saved = await SpbUploadQueue.instance.enqueue(
          matrixId: route.id,
          slot: slot,
          sourcePath: path,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? 'Koneksi belum stabil. Bukti SPB disimpan dan akan '
                        'diunggah otomatis.'
                  : 'Bukti gagal disimpan. Coba lagi.',
            ),
          ),
        );
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal mengunggah SPB: $error')));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<DriverSpbRoute> complete = _routes
        .where((DriverSpbRoute r) => r.complete)
        .toList(growable: false);
    final List<DriverSpbRoute> missing = _routes
        .where((DriverSpbRoute r) => !r.complete)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    GhostIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'SURAT PERINTAH BARANG',
                            style: StarsText.overline,
                          ),
                          SizedBox(height: 6),
                          Text('SPB', style: StarsText.display),
                        ],
                      ),
                    ),
                    if (!_loading && _error == null)
                      StatusBadge(
                        label: '${missing.length} belum',
                        color: missing.isEmpty
                            ? StarsPalette.present
                            : StarsPalette.primary,
                        dense: true,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Rute dari koordinator bulan ini. Slot muat dan bongkar yang '
                  'belum ada bisa langsung dipindai dari kartu rutenya.',
                  style: StarsText.body.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(_error!, style: StarsText.body),
                        const SizedBox(height: 12),
                        ChromeButton(
                          label: 'Coba lagi',
                          icon: Icons.refresh_rounded,
                          onPressed: _load,
                          height: 44,
                        ),
                      ],
                    ),
                  )
                else if (_routes.isEmpty)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Belum ada rute dari koordinator bulan ini. SPB muncul '
                      'setelah matriks KM berisi penugasan untuk Anda.',
                      style: StarsText.body.copyWith(fontSize: 12),
                    ),
                  )
                else ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _SpbStat(
                          label: 'sudah ada',
                          value: '${complete.length}',
                          color: StarsPalette.present,
                          icon: Icons.verified_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SpbStat(
                          label: 'belum ada',
                          value: '${missing.length}',
                          color: StarsPalette.primary,
                          icon: Icons.upload_file_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SectionHeader(
                    title: 'SPB sudah ada',
                    eyebrow: 'Muat & bongkar lengkap',
                    trailing: Text(
                      '${complete.length} rute',
                      style: StarsText.label.copyWith(fontSize: 10.5),
                    ),
                  ),
                  if (complete.isEmpty)
                    _hint('Belum ada rute dengan SPB muat dan bongkar lengkap.')
                  else
                    StarsCard(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 14,
                      ),
                      child: Column(
                        children: <Widget>[
                          for (
                            int index = 0;
                            index < complete.length;
                            index++
                          ) ...<Widget>[
                            if (index > 0) const Hairline(),
                            _SpbTile(route: complete[index]),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 22),
                  SectionHeader(
                    title: 'Belum ada SPB',
                    eyebrow: 'Perlu diunggah',
                    trailing: Text(
                      '${missing.length} rute',
                      style: StarsText.label.copyWith(fontSize: 10.5),
                    ),
                  ),
                  if (missing.isEmpty)
                    _hint(
                      'Semua rute bulan ini sudah punya SPB muat dan bongkar.',
                    )
                  else
                    for (final DriverSpbRoute route in missing)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SpbTile(
                          route: route,
                          busy: _busy,
                          onUpload: _upload,
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hint(String message) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Text(message, style: StarsText.body.copyWith(fontSize: 12)),
    );
  }
}

const List<String> _monthsShort = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _dateLabel(String iso) {
  final DateTime? parsed = DateTime.tryParse(iso)?.toLocal();
  if (parsed == null) return iso;
  return '${parsed.day} ${_monthsShort[parsed.month - 1]}';
}

String _dateTimeLabel(String iso) {
  final DateTime? parsed = DateTime.tryParse(iso)?.toLocal();
  if (parsed == null) return iso;
  final String hour = parsed.hour.toString().padLeft(2, '0');
  final String minute = parsed.minute.toString().padLeft(2, '0');
  return '${_dateLabel(iso)} $hour:$minute';
}

String _kmLabel(double km) =>
    km == km.roundToDouble() ? '${km.round()}' : km.toStringAsFixed(1);

class _SpbStat extends StatelessWidget {
  const _SpbStat({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 10),
          Text(
            value,
            style: StarsText.numeric.copyWith(fontSize: 24, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            style: StarsText.overline.copyWith(fontSize: 9, letterSpacing: 1.1),
          ),
        ],
      ),
    );
  }
}

class _SpbTile extends StatelessWidget {
  const _SpbTile({required this.route, this.onUpload, this.busy});

  final DriverSpbRoute route;
  final Future<void> Function(DriverSpbRoute route, String slot)? onUpload;
  final String? busy;

  bool _uploading(String slot) => busy == '${route.id}:$slot';

  @override
  Widget build(BuildContext context) {
    final String title =
        route.routeCode ?? route.contractNumber ?? 'Rute harian';
    final String routeLine = <String?>[
      route.origin,
      route.destination,
    ].whereType<String>().where((String value) => value.isNotEmpty).join(' → ');
    final String meta = <String?>[
      route.region,
      route.korlap == null ? null : 'Korlap ${route.korlap}',
      route.unitPlate,
      route.dispatchDate == null ? null : _dateLabel(route.dispatchDate!),
      route.km == null ? null : '${_kmLabel(route.km!)} km',
    ].whereType<String>().join(' · ');
    final bool pendingLoad = SpbUploadQueue.instance.isPending(
      route.id,
      'load',
    );
    final bool pendingUnload = SpbUploadQueue.instance.isPending(
      route.id,
      'unload',
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.title.copyWith(fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: route.complete ? 'Lengkap' : 'Belum lengkap',
                color: route.complete
                    ? StarsPalette.present
                    : StarsPalette.primary,
                dense: true,
              ),
            ],
          ),
          if (routeLine.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              routeLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StarsText.body.copyWith(fontSize: 11.5),
            ),
          ],
          if (meta.isNotEmpty) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              meta,
              style: StarsText.label.copyWith(
                fontSize: 10,
                color: StarsPalette.inkMuted,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _SlotChip(
                  label: 'SPB muat',
                  uploaded: route.spbLoad,
                  uploadedAt: route.spbLoadAt,
                  busy: _uploading('load'),
                  pending: pendingLoad,
                  onTap: onUpload == null || route.spbLoad || pendingLoad
                      ? null
                      : () => onUpload!(route, 'load'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SlotChip(
                  label: 'SPB bongkar',
                  uploaded: route.spbUnload,
                  uploadedAt: route.spbUnloadAt,
                  busy: _uploading('unload'),
                  pending: pendingUnload,
                  onTap: onUpload == null || route.spbUnload || pendingUnload
                      ? null
                      : () => onUpload!(route, 'unload'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.label,
    required this.uploaded,
    required this.uploadedAt,
    required this.busy,
    required this.pending,
    this.onTap,
  });

  final String label;
  final bool uploaded;
  final String? uploadedAt;
  final bool busy;
  final bool pending;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = pending
        ? StarsPalette.late
        : uploaded
        ? StarsPalette.present
        : StarsPalette.primary;
    final String detail = busy
        ? 'Mengunggah…'
        : pending
        ? 'Menunggu sinyal'
        : uploaded
        ? (uploadedAt == null ? 'Tersimpan' : _dateTimeLabel(uploadedAt!))
        : 'Belum ada · ketuk';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: <Widget>[
            if (busy)
              SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            else
              Icon(
                pending
                    ? Icons.cloud_off_rounded
                    : uploaded
                    ? Icons.check_circle_rounded
                    : Icons.upload_file_rounded,
                size: 14,
                color: color,
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.label.copyWith(
                      fontSize: 9,
                      color: StarsPalette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
