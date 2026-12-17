import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'attendance_service.dart';

/// Satu sampel lokasi linimasa: waktu, koordinat, dan status radius terhadap
/// titik absensi terdekat.
class TimelinePoint {
  const TimelinePoint({
    required this.at,
    required this.latitude,
    required this.longitude,
    this.inside = false,
    this.pointName,
    this.distanceMeters,
  });

  factory TimelinePoint.fromJson(Map<String, dynamic> data) => TimelinePoint(
    at:
        DateTime.tryParse(data['at']?.toString() ?? '')?.toLocal() ??
        DateTime.now(),
    latitude: (data['lat'] as num?)?.toDouble() ?? 0,
    longitude: (data['lng'] as num?)?.toDouble() ?? 0,
    inside: data['in'] == true,
    pointName: data['point']?.toString(),
    distanceMeters: (data['d'] as num?)?.toDouble(),
  );

  final DateTime at;
  final double latitude;
  final double longitude;

  /// True bila sampel berada di dalam radius titik absensi terdekat.
  final bool inside;
  final String? pointName;
  final double? distanceMeters;

  Map<String, Object?> toJson() => <String, Object?>{
    'at': at.toUtc().toIso8601String(),
    'lat': latitude,
    'lng': longitude,
    'in': inside,
    if (pointName != null) 'point': pointName,
    if (distanceMeters != null) 'd': distanceMeters,
  };
}

/// Perekam linimasa lokasi: satu sampel tiap 7 detik, disimpan lokal dulu
/// (tahan offline), lalu dipakai layar Profil → Linimasa untuk peta + status
/// di dalam/di luar radius titik absensi.
final class LocationTimelineService extends ChangeNotifier {
  LocationTimelineService._();

  static final LocationTimelineService instance = LocationTimelineService._();

  static const Duration interval = Duration(seconds: 7);
  static const String _storeKey = 'stars_location_timeline';
  static const String _enabledKey = 'stars_location_timeline_enabled';
  static const int _maxPoints = 5000;

  final List<TimelinePoint> _points = <TimelinePoint>[];
  Timer? _timer;
  List<AttendancePoint> _attendancePoints = const <AttendancePoint>[];
  bool _busy = false;
  bool _enabled = false;
  bool _loaded = false;
  int _sinceSave = 0;
  String? _error;

  List<TimelinePoint> get points => List<TimelinePoint>.unmodifiable(_points);
  TimelinePoint? get latest => _points.isEmpty ? null : _points.last;
  bool get enabled => _enabled;
  bool get running => _timer != null;
  String? get error => _error;

  /// Muat riwayat dari penyimpanan lokal (sekali).
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_storeKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final List<dynamic> rows = jsonDecode(raw) as List<dynamic>;
        _points
          ..clear()
          ..addAll(
            rows
                .whereType<Map>()
                .map(
                  (Map row) =>
                      TimelinePoint.fromJson(Map<String, dynamic>.from(row)),
                )
                .where(
                  (TimelinePoint p) => p.latitude != 0 || p.longitude != 0,
                ),
          );
      } catch (error) {
        debugPrint('Linimasa: riwayat tidak terbaca: $error');
      }
    }
    notifyListeners();
  }

  /// Dipanggil saat aplikasi mulai: linimasa selalu aktif, jadi langsung
  /// merekam begitu izin lokasi sudah diberikan (tanpa dialog).
  Future<void> autoStart() async {
    await load();
    try {
      final LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        start();
      }
    } catch (error) {
      debugPrint('Linimasa: auto-start gagal: $error');
    }
  }

  /// Aktifkan perekaman (meminta izin lokasi bila belum).
  Future<bool> enable() async {
    await load();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _error = 'GPS nonaktif. Aktifkan lokasi perangkat lalu coba lagi.';
        notifyListeners();
        return false;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _error = 'Izin lokasi ditolak. Linimasa butuh izin lokasi.';
        notifyListeners();
        return false;
      }
      _enabled = true;
      _error = null;
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, true);
      start();
      return true;
    } catch (error) {
      _error = 'Linimasa gagal diaktifkan: $error';
      notifyListeners();
      return false;
    }
  }

  void start() {
    _enabled = true;
    if (_timer != null) return;
    unawaited(_sample());
    _timer = Timer.periodic(interval, (_) => unawaited(_sample()));
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    unawaited(_save());
    notifyListeners();
  }

  /// Linimasa tidak bisa dimatikan pengguna; [stop] hanya untuk logout.
  Future<void> disable() async {
    stop();
    _enabled = false;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    notifyListeners();
  }

  Future<void> clear() async {
    _points.clear();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storeKey);
    notifyListeners();
  }

  Future<void> _sample() async {
    if (_busy) return;
    _busy = true;
    try {
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );
      await _ensureAttendancePoints();

      final AttendancePointMatch? match = nearestAttendancePoint(
        _attendancePoints,
        position.latitude,
        position.longitude,
      );

      _points.add(
        TimelinePoint(
          at: DateTime.now(),
          latitude: position.latitude,
          longitude: position.longitude,
          inside: match?.inside ?? false,
          pointName: match?.point.name,
          distanceMeters: match?.distanceMeters,
        ),
      );
      if (_points.length > _maxPoints) {
        _points.removeRange(0, _points.length - _maxPoints);
      }
      _error = null;
      notifyListeners();

      _sinceSave += 1;
      if (_sinceSave >= 5) {
        _sinceSave = 0;
        unawaited(_save());
      }
    } catch (error) {
      _error = 'Lokasi belum terbaca: $error';
      notifyListeners();
    } finally {
      _busy = false;
    }
  }

  Future<void> _ensureAttendancePoints() async {
    if (_attendancePoints.isNotEmpty) return;
    try {
      final AttendanceContext context = await AttendanceService.instance
          .loadContext();
      _attendancePoints = context.points;
    } catch (error) {
      // Offline / shift belum diatur: radius belum bisa dihitung, sampel tetap
      // direkam supaya linimasa tidak bolong.
      debugPrint('Linimasa: titik absensi belum termuat: $error');
    }
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storeKey,
        jsonEncode(
          _points.map((TimelinePoint p) => p.toJson()).toList(growable: false),
        ),
      );
    } catch (error) {
      debugPrint('Linimasa: gagal menyimpan: $error');
    }
  }
}
