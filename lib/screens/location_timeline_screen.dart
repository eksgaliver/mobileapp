import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/location_timeline.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'leave_screen.dart';

/// Profil → Linimasa: rekaman lokasi tiap 7 detik (tersimpan lokal walau
/// offline), peta titik lokasi, dan status di dalam/di luar radius absensi.
class LocationTimelineScreen extends StatefulWidget {
  const LocationTimelineScreen({super.key});

  @override
  State<LocationTimelineScreen> createState() => _LocationTimelineScreenState();
}

class _LocationTimelineScreenState extends State<LocationTimelineScreen> {
  final LocationTimelineService _service = LocationTimelineService.instance;

  @override
  void initState() {
    super.initState();
    _service.load();
    // Linimasa berjalan otomatis; layar ini hanya memastikan izin lokasi
    // sudah diberikan (bila belum, izin diminta sekali di sini).
    unawaited(_ensureRunning());
  }

  Future<void> _ensureRunning() async {
    await _service.load();
    if (_service.running) return;
    await _service.enable();
  }

  Future<void> _openCorrection() async {
    final String? action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: StarsPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Koreksi absen dari linimasa',
                style: StarsText.title.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text(
                'Pilih absen yang terlewat. Titik linimasa terakhir otomatis '
                'dilampirkan sebagai bukti.',
                style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.login_rounded,
                  color: StarsPalette.primary,
                ),
                title: const Text('Lupa clock-in (Masuk)'),
                onTap: () => Navigator.of(sheetContext).pop('clock_in'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.logout_rounded,
                  color: StarsPalette.late,
                ),
                title: const Text('Lupa clock-out (Keluar)'),
                onTap: () => Navigator.of(sheetContext).pop('clock_out'),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;
    final List<TimelinePoint> points = _service.points;
    final TimelinePoint? latest = points.isEmpty ? null : points.last;
    final Map<String, dynamic>? appeal = latest == null
        ? null
        : <String, dynamic>{
            'action': action,
            'latitude': latest.latitude,
            'longitude': latest.longitude,
            'at': latest.at.toUtc().toIso8601String(),
            'source': 'timeline',
          };
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            LeaveScreen(initialType: 'koreksi_absen', appeal: appeal),
      ),
    );
  }

  Future<void> _clear() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Hapus riwayat linimasa?'),
        content: const Text(
          'Semua sampel lokasi di perangkat ini akan dihapus. Rekaman tetap '
          'berjalan otomatis.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _service.clear();
  }

  String _meters(double? value) {
    if (value == null) return '—';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)} km';
    return '±${value.round()} m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: _service,
            builder: (BuildContext context, _) {
              final List<TimelinePoint> points = _service.points;
              final TimelinePoint? latest = _service.latest;
              final bool known = latest?.pointName != null;
              final Color tone = latest == null || !known
                  ? StarsPalette.inkMuted
                  : (latest.inside
                        ? StarsPalette.present
                        : StarsPalette.absent);
              final String status = latest == null
                  ? 'Belum ada sampel'
                  : !known
                  ? 'Radius belum diketahui'
                  : latest.inside
                  ? 'Di dalam radius'
                  : 'Di luar radius';

              return ListView(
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
                            Text('PROFIL · LOKASI', style: StarsText.overline),
                            SizedBox(height: 6),
                            Text('Linimasa', style: StarsText.display),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  StarsCard(
                    radius: 20,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            StatusBadge(
                              label: _service.running
                                  ? 'merekam otomatis'
                                  : 'menunggu izin',
                              color: _service.running
                                  ? StarsPalette.present
                                  : StarsPalette.inkMuted,
                              dense: true,
                            ),
                            const Spacer(),
                            StatusBadge(
                              label: status,
                              color: tone,
                              dense: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          latest == null
                              ? 'Lokasi direkam tiap 7 detik dan disimpan di '
                                    'perangkat, jadi tetap tercatat saat offline.'
                              : 'Terakhir ${formatClockWibSeconds(latest.at)} WIB · '
                                    '${latest.pointName ?? 'titik absensi belum termuat'} · '
                                    '${_meters(latest.distanceMeters)}',
                          style: StarsText.body.copyWith(
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                        if (_service.error != null) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            _service.error!,
                            style: StarsText.label.copyWith(
                              color: StarsPalette.late,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _openCorrection,
                                icon: const Icon(
                                  Icons.assignment_turned_in_rounded,
                                  size: 16,
                                ),
                                label: const Text('Ajukan absensi'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            IconButton(
                              tooltip: 'Hapus riwayat',
                              onPressed: points.isEmpty ? null : _clear,
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                          ],
                        ),
                        if (!_service.running &&
                            _service.error != null) ...<Widget>[
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _ensureRunning,
                              icon: const Icon(
                                Icons.location_on_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'Izinkan lokasi untuk linimasa',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (points.isNotEmpty) ...<Widget>[
                    StarsCard(
                      radius: 20,
                      padding: EdgeInsets.zero,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: SizedBox(
                          height: 280,
                          child: Stack(
                            children: <Widget>[
                              FlutterMap(
                                options: MapOptions(
                                  initialCenter: LatLng(
                                    latest!.latitude,
                                    latest.longitude,
                                  ),
                                  initialZoom: 16,
                                  interactionOptions: const InteractionOptions(
                                    flags:
                                        InteractiveFlag.all &
                                        ~InteractiveFlag.rotate,
                                  ),
                                ),
                                children: <Widget>[
                                  TileLayer(
                                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName:
                                        'com.stars.raihanrivana',
                                  ),
                                  if (points.length > 1)
                                    PolylineLayer(
                                      polylines: <Polyline<Object>>[
                                        Polyline<Object>(
                                          points: points
                                              .map(
                                                (TimelinePoint p) => LatLng(
                                                  p.latitude,
                                                  p.longitude,
                                                ),
                                              )
                                              .toList(),
                                          strokeWidth: 4,
                                          color: StarsPalette.primary,
                                        ),
                                      ],
                                    ),
                                  MarkerLayer(
                                    markers: <Marker>[
                                      for (final TimelinePoint point
                                          in points.length > 120
                                              ? points.sublist(
                                                  points.length - 120,
                                                )
                                              : points)
                                        Marker(
                                          point: LatLng(
                                            point.latitude,
                                            point.longitude,
                                          ),
                                          width: 8,
                                          height: 8,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: point.inside
                                                  ? StarsPalette.present
                                                  : StarsPalette.absent,
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 1,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Marker(
                                        point: LatLng(
                                          latest.latitude,
                                          latest.longitude,
                                        ),
                                        width: 34,
                                        height: 34,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white,
                                            border: Border.all(
                                              color: tone,
                                              width: 3,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.my_location_rounded,
                                            size: 16,
                                            color: tone,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Positioned(
                                left: 8,
                                bottom: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '© OpenStreetMap',
                                    style: StarsText.label.copyWith(
                                      fontSize: 8.5,
                                      color: StarsPalette.inkFaint,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    StarsCard(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Text(
                                'Sampel terakhir',
                                style: StarsText.title,
                              ),
                              const Spacer(),
                              Text(
                                '${points.length} titik · 7 dtk',
                                style: StarsText.label.copyWith(
                                  fontSize: 10,
                                  color: StarsPalette.inkFaint,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final TimelinePoint point
                              in points.reversed.take(12))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    point.inside
                                        ? Icons.check_circle_rounded
                                        : Icons.cancel_rounded,
                                    size: 14,
                                    color: point.inside
                                        ? StarsPalette.present
                                        : StarsPalette.absent,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatClockWibSeconds(point.at),
                                    style: StarsText.mono.copyWith(
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      point.pointName ??
                                          'Di luar jangkauan titik absensi',
                                      overflow: TextOverflow.ellipsis,
                                      style: StarsText.body.copyWith(
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _meters(point.distanceMeters),
                                    style: StarsText.label.copyWith(
                                      fontSize: 10,
                                      color: StarsPalette.inkFaint,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ] else
                    StarsCard(
                      radius: 20,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(
                            Icons.timeline_rounded,
                            size: 22,
                            color: StarsPalette.inkMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belum ada rekaman',
                            style: StarsText.title.copyWith(fontSize: 14),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Linimasa berjalan otomatis dan tidak bisa '
                            'dihentikan. Sampel muncul begitu izin lokasi '
                            'diberikan — tetap tercatat walau offline.',
                            style: StarsText.body.copyWith(
                              fontSize: 12,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
