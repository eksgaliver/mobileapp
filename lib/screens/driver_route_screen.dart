import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/connectivity_service.dart';
import '../core/driver_route.dart';
import '../core/formatters.dart';
import '../core/offline_cache.dart';
import '../core/theme.dart';
import '../widgets/cached_data_notice.dart';
import '../widgets/chrome.dart';

/// Detail rute yang diterima supir: status, tujuan, KM, SPB, dan peta
/// muat → bongkar memakai OpenStreetMap (tanpa API key).
class DriverRouteScreen extends StatefulWidget {
  const DriverRouteScreen({super.key, this.matrixId});

  /// Baris matriks KM dari payload notifikasi DO yang baru diterima.
  final String? matrixId;

  @override
  State<DriverRouteScreen> createState() => _DriverRouteScreenState();
}

class _DriverRouteScreenState extends State<DriverRouteScreen>
    with ConnectionRecovery<DriverRouteScreen> {
  DriverRoute? _route;
  String? _error;
  bool _loading = true;
  DateTime? _cachedAt;
  Position? _driverPosition;
  String? _locationError;
  bool _locating = false;
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _load();
    unawaited(_locate());
  }

  /// Posisi supir saat ini untuk ditandai di peta + jarak ke PKS (bongkar).
  Future<void> _locate() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!mounted) return;
        setState(() {
          _locating = false;
          _locationError = 'GPS nonaktif. Aktifkan lokasi perangkat.';
        });
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _locating = false;
          _locationError = 'Izin lokasi ditolak. Posisi supir tidak tampil.';
        });
        return;
      }
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(() {
        _driverPosition = position;
        _locating = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = 'Lokasi tidak terbaca: $error';
      });
    }
  }

  void _recenter() {
    final Position? position = _driverPosition;
    if (position == null) return;
    try {
      _mapController.move(LatLng(position.latitude, position.longitude), 14);
    } catch (_) {
      // Peta belum siap; abaikan.
    }
  }

  /// Buka Google Maps / aplikasi peta bawaan ke satu titik.
  Future<void> _openMaps({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    final String geo =
        'geo:$latitude,$longitude'
        '?q=$latitude,$longitude(${Uri.encodeComponent(label)})';
    try {
      await AndroidIntent(action: 'action_view', data: geo).launch();
      return;
    } catch (_) {
      // Beberapa perangkat tidak punya handler `geo:`; pakai tautan universal.
    }
    try {
      await AndroidIntent(
        action: 'action_view',
        data:
            'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude',
      ).launch();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tidak bisa membuka Maps: $error')),
      );
    }
  }

  /// Sinyal pulih: muat ulang detail rute & status SPB.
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
      final DriverRoute? route = await fetchDriverRoute(
        matrixId: widget.matrixId,
      );
      if (!mounted) return;
      setState(() {
        _route = route;
        _cachedAt = null;
        _loading = false;
      });
    } catch (error) {
      final CachedPayload? cached = await readPayloadCache('driver_route');
      if (!mounted) return;
      if (cached != null) {
        setState(() {
          _route = DriverRoute.fromJson(cached.data);
          _cachedAt = cached.savedAt;
          _loading = false;
          _error = null;
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Rute tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  static String _date(String? value) {
    if (value == null || value.isEmpty) return '—';
    final DateTime? parsed = DateTime.tryParse(value)?.toLocal();
    if (parsed == null) return value;
    const List<String> months = <String>[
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
    return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    final DriverRoute? route = _route;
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text('RUTE AKTIF', style: StarsText.overline),
                          const SizedBox(height: 6),
                          Text(
                            route?.routeCode?.trim().isNotEmpty == true
                                ? route!.routeCode!
                                : 'Detail rute',
                            style: StarsText.display.copyWith(fontSize: 24),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Rute tidak dapat dimuat',
                          style: StarsText.title.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _error!,
                          style: StarsText.body.copyWith(
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  )
                else if (route == null)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.alt_route_rounded,
                          size: 22,
                          color: StarsPalette.inkMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Belum ada rute aktif',
                          style: StarsText.title.copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Rute muncul di sini setelah koordinator menugaskan '
                          'unit untuk Anda. Tarik ke bawah untuk memuat ulang.',
                          style: StarsText.body.copyWith(
                            fontSize: 12,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...<Widget>[
                  if (_cachedAt != null) ...<Widget>[
                    CachedDataNotice(
                      savedAt: _cachedAt!,
                      label: 'Rute tersimpan',
                    ),
                    const SizedBox(height: 10),
                  ],
                  _StatusCard(route: route),
                  const SizedBox(height: 12),
                  _RouteMap(
                    route: route,
                    driver: _driverPosition,
                    mapController: _mapController,
                    onRecenter: _driverPosition == null ? null : _recenter,
                  ),
                  const SizedBox(height: 12),
                  _DriverPositionCard(
                    route: route,
                    driver: _driverPosition,
                    error: _locationError,
                    locating: _locating,
                    onRefresh: _locate,
                    onOpenMaps: _openMaps,
                  ),
                  const SizedBox(height: 12),
                  _DetailCard(route: route),
                  const SizedBox(height: 12),
                  _SpbCard(route: route),
                  const SizedBox(height: 14),
                  Text(
                    'Peta memakai OpenStreetMap. Titik rute diambil dari master '
                    'rute; tanda biru adalah posisi supir saat ini.',
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      height: 1.5,
                      color: StarsPalette.inkFaint,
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
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.route});

  final DriverRoute route;

  @override
  Widget build(BuildContext context) {
    final Color tone = route.isStandby
        ? StarsPalette.inkMuted
        : route.status == 'assigned'
        ? StarsPalette.present
        : StarsPalette.late;
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(
                label: route.displayStatusLabel,
                color: tone,
                dense: true,
              ),
              const Spacer(),
              Text(
                _DriverRouteScreenState._date(route.dispatchDate),
                style: StarsText.label.copyWith(
                  fontSize: 10,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            route.customer?.trim().isNotEmpty == true
                ? route.customer!
                : 'Tujuan belum diisi',
            style: StarsText.headline.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            route.commodity?.trim().isNotEmpty == true
                ? route.commodity!
                : 'Komoditas belum diisi',
            style: StarsText.body.copyWith(fontSize: 12),
          ),
          if (route.isStandby) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Tujuan rute belum diisi. Status standby sampai koordinator '
              'melengkapi rute.',
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                color: StarsPalette.late,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RouteMap extends StatelessWidget {
  const _RouteMap({
    required this.route,
    required this.driver,
    required this.mapController,
    required this.onRecenter,
  });

  final DriverRoute route;
  final Position? driver;
  final MapController mapController;
  final VoidCallback? onRecenter;

  @override
  Widget build(BuildContext context) {
    final LatLng? origin = route.hasOrigin
        ? LatLng(route.originLat!, route.originLng!)
        : null;
    final LatLng? destination = route.hasDestination
        ? LatLng(route.destinationLat!, route.destinationLng!)
        : null;
    final LatLng? driverPoint = driver == null
        ? null
        : LatLng(driver!.latitude, driver!.longitude);
    final List<LatLng> points = <LatLng>[?origin, ?destination];

    if (points.isEmpty && driverPoint == null) {
      return StarsCard(
        radius: 18,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            const Icon(
              Icons.map_outlined,
              size: 18,
              color: StarsPalette.inkMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Titik peta belum tersedia untuk rute ini. Lengkapi koordinat '
                'muat/bongkar di menu Rute pada portal web.',
                style: StarsText.body.copyWith(fontSize: 12, height: 1.5),
              ),
            ),
          ],
        ),
      );
    }

    final LatLng center = points.isNotEmpty ? points.first : driverPoint!;
    return StarsCard(
      radius: 18,
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 260,
          child: Stack(
            children: <Widget>[
              FlutterMap(
                mapController: mapController,
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: points.length > 1 ? 8.5 : 12,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: <Widget>[
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.stars.raihanrivana',
                  ),
                  if (points.length > 1)
                    PolylineLayer(
                      polylines: <Polyline<Object>>[
                        Polyline<Object>(
                          points: points,
                          strokeWidth: 4,
                          color: StarsPalette.primary,
                        ),
                      ],
                    ),
                  // Garis putus-putus supir → PKS: makin pendek, makin dekat.
                  if (driverPoint != null && destination != null)
                    PolylineLayer(
                      polylines: <Polyline<Object>>[
                        Polyline<Object>(
                          points: <LatLng>[driverPoint, destination],
                          strokeWidth: 3,
                          color: const Color(0xFF1D7AF3),
                          pattern: StrokePattern.dashed(
                            segments: <double>[8, 6],
                          ),
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: <Marker>[
                      if (origin != null)
                        Marker(
                          point: origin,
                          width: 34,
                          height: 34,
                          child: const _Pin(
                            icon: Icons.storefront_rounded,
                            color: StarsPalette.primary,
                          ),
                        ),
                      if (destination != null)
                        Marker(
                          point: destination,
                          width: 34,
                          height: 34,
                          child: const _Pin(
                            icon: Icons.location_on_rounded,
                            color: StarsPalette.absent,
                          ),
                        ),
                      if (driverPoint != null)
                        Marker(
                          point: driverPoint,
                          width: 36,
                          height: 36,
                          child: const _DriverPin(),
                        ),
                    ],
                  ),
                ],
              ),
              if (onRecenter != null)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.92),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Pusatkan ke lokasi saya',
                      onPressed: onRecenter,
                      icon: const Icon(
                        Icons.my_location_rounded,
                        size: 18,
                        color: Color(0xFF1D7AF3),
                      ),
                    ),
                  ),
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
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
      ),
      child: Icon(icon, size: 16, color: color),
    );
  }
}

/// Titik biru posisi supir saat ini di atas peta.
class _DriverPin extends StatelessWidget {
  const _DriverPin();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x331D7AF3),
      ),
      child: Center(
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF1D7AF3),
            border: Border.all(color: Colors.white, width: 3),
          ),
        ),
      ),
    );
  }
}

/// Kartu posisi supir: koordinat terakhir, jarak ke PKS (bongkar), status
/// dekat/jauh, dan tombol buka Google Maps untuk PKS maupun titik muat.
class _DriverPositionCard extends StatelessWidget {
  const _DriverPositionCard({
    required this.route,
    required this.driver,
    required this.error,
    required this.locating,
    required this.onRefresh,
    required this.onOpenMaps,
  });

  final DriverRoute route;
  final Position? driver;
  final String? error;
  final bool locating;
  final Future<void> Function() onRefresh;
  final Future<void> Function({
    required double latitude,
    required double longitude,
    required String label,
  })
  onOpenMaps;

  String _distanceLabel(double km) =>
      km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';

  @override
  Widget build(BuildContext context) {
    final LatLng? destination = route.hasDestination
        ? LatLng(route.destinationLat!, route.destinationLng!)
        : null;
    final LatLng? driverPoint = driver == null
        ? null
        : LatLng(driver!.latitude, driver!.longitude);
    final double? km = driverPoint != null && destination != null
        ? const Distance().as(LengthUnit.Kilometer, driverPoint, destination)
        : null;

    final (String status, Color tone) = km == null
        ? ('Lokasi belum diketahui', StarsPalette.inkMuted)
        : km <= 5
        ? ('Dekat PKS', StarsPalette.present)
        : km <= 30
        ? ('Menuju PKS', StarsPalette.late)
        : ('Jauh dari PKS', StarsPalette.absent);

    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.my_location_rounded,
                size: 17,
                color: Color(0xFF1D7AF3),
              ),
              const SizedBox(width: 8),
              Text(
                'Posisi supir',
                style: StarsText.title.copyWith(fontSize: 12.5),
              ),
              const Spacer(),
              StatusBadge(label: status, color: tone, dense: true),
              const SizedBox(width: 4),
              if (locating)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  tooltip: 'Perbarui lokasi',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            driver == null
                ? (error ?? 'Mencari lokasi supir…')
                : '${driver!.latitude.toStringAsFixed(5)}, '
                      '${driver!.longitude.toStringAsFixed(5)} · '
                      '${formatClockWib(driver!.timestamp.toLocal())} WIB',
            style: StarsText.body.copyWith(
              fontSize: 11.5,
              height: 1.45,
              color: driver == null && error != null
                  ? StarsPalette.absent
                  : StarsPalette.inkMuted,
            ),
          ),
          if (km != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Jarak ke ${route.destinationLabel ?? 'PKS'}: '
              '${_distanceLabel(km)}',
              style: StarsText.title.copyWith(fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (destination != null)
                FilledButton.icon(
                  onPressed: () => onOpenMaps(
                    latitude: destination.latitude,
                    longitude: destination.longitude,
                    label: route.destinationLabel ?? 'PKS',
                  ),
                  icon: const Icon(Icons.navigation_rounded, size: 16),
                  label: Text('Maps ke ${route.destinationLabel ?? 'PKS'}'),
                ),
              if (route.hasOrigin)
                OutlinedButton.icon(
                  onPressed: () => onOpenMaps(
                    latitude: route.originLat!,
                    longitude: route.originLng!,
                    label: route.originLabel ?? 'Muat',
                  ),
                  icon: const Icon(Icons.storefront_rounded, size: 16),
                  label: const Text('Maps ke muat'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.route});

  final DriverRoute route;

  @override
  Widget build(BuildContext context) {
    final int? km = route.km?.round();
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: <Widget>[
          _row(
            context,
            'Muat',
            route.originLabel ?? route.destinationLabel ?? '—',
          ),
          const Hairline(),
          _row(context, 'Bongkar', route.destinationLabel ?? '—'),
          const Hairline(),
          _row(context, 'Jarak', km == null ? '—' : '$km km'),
          const Hairline(),
          _row(context, 'No kontrak / SJ', route.contractNumber ?? '—'),
          const Hairline(),
          _row(context, 'Unit', route.unitPlate ?? '—'),
          if (route.driverWage != null && route.driverWage! > 0) ...<Widget>[
            const Hairline(),
            _row(
              context,
              'Upah supir',
              formatRupiah(route.driverWage!),
              highlight: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool highlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: StarsText.title.copyWith(
                fontSize: 12.5,
                color: highlight ? StarsPalette.present : null,
                fontWeight: highlight ? FontWeight.w700 : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpbCard extends StatelessWidget {
  const _SpbCard({required this.route});

  final DriverRoute route;

  @override
  Widget build(BuildContext context) {
    Widget item(String label, bool done) {
      return Expanded(
        child: Row(
          children: <Widget>[
            Icon(
              done
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 16,
              color: done ? StarsPalette.present : StarsPalette.inkFaint,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: StarsText.label.copyWith(
                  fontSize: 10.5,
                  color: done ? StarsPalette.ink : StarsPalette.inkMuted,
                  fontWeight: done ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Dokumen SPB', style: StarsText.title.copyWith(fontSize: 12.5)),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              item('SPB muat', route.spbLoad),
              item('SPB bongkar', route.spbUnload),
            ],
          ),
          if (route.verifiedAt != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Terverifikasi admin · ${_DriverRouteScreenState._date(route.verifiedAt)}',
              style: StarsText.label.copyWith(
                fontSize: 10,
                color: StarsPalette.present,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
