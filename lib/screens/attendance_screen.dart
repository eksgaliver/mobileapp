import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_config.dart';
import '../core/app_preferences.dart';
import '../core/attendance_service.dart';
import '../core/connectivity_service.dart';
import '../core/face_verification.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'attendance_camera_screen.dart';

/// Absensi karyawan: geofence titik absensi + selfie dari kamera aplikasi,
/// dikirim ke API ERP sehingga rekap di dashboard web ikut terisi.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen>
    with ConnectionRecovery<AttendanceScreen> {
  AttendanceContext? _context;
  Position? _position;
  AttendancePointMatch? _match;
  bool _loading = true;
  bool _locating = false;
  bool _busy = false;
  bool _faceModelReady = false;
  bool _faceVerifying = false;
  String? _error;
  String? _locationError;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _checkFaceModel();
    // Jam berjalan (WIB) supaya karyawan melihat waktu absen yang akan dicatat.
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  /// Model verifikasi wajah bersifat opsional; status ditampilkan di layar.
  Future<void> _checkFaceModel() async {
    final bool ready = await FaceVerificationService.instance
        .isModelAvailable();
    if (!mounted) return;
    setState(() => _faceModelReady = ready);
  }

  /// Sinyal pulih: muat ulang konteks absensi otomatis.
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
      final AttendanceContext context = await AttendanceService.instance
          .loadContext();
      if (!mounted) return;
      setState(() {
        _context = context;
        _loading = false;
      });
      await _refreshLocation();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = attendanceErrorMessage(error);
      });
    }
  }

  Future<void> _refreshLocation() async {
    final AttendanceContext? context = _context;
    if (context == null || context.points.isEmpty) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final Position position = await AttendanceService.instance
          .currentPosition();
      if (!mounted) return;
      setState(() {
        _position = position;
        _match = nearestAttendancePoint(
          context.points,
          position.latitude,
          position.longitude,
        );
        _locating = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locating = false;
        _locationError = attendanceErrorMessage(error);
      });
    }
  }

  Future<void> _clockIn() async {
    final AttendanceContext? attendance = _context;
    if (attendance == null || _busy) return;

    setState(() => _busy = true);
    try {
      // Posisi dibaca tepat sebelum foto supaya geofence memakai titik terkini.
      final Position position = await AttendanceService.instance
          .currentPosition();
      final AttendancePointMatch? match = nearestAttendancePoint(
        attendance.points,
        position.latitude,
        position.longitude,
      );
      if (!mounted) return;
      setState(() {
        _position = position;
        _match = match;
      });

      if (match == null) {
        setState(() => _busy = false);
        await _notice(
          icon: Icons.location_off_rounded,
          tone: StarsPalette.absent,
          title: 'Titik absensi belum diatur',
          message:
              'HRD belum memasang titik absensi untuk akun ini. Hubungi HRD '
              'agar shift dan lokasi absensi dipasang.',
        );
        return;
      }
      if (!match.inside) {
        setState(() => _busy = false);
        await _notice(
          icon: Icons.wrong_location_rounded,
          tone: StarsPalette.absent,
          title: 'Di luar radius absensi',
          message:
              'Anda berjarak ${_meters(match.distanceMeters)} dari '
              '${match.point.name}. Radius yang diizinkan '
              '${_meters(match.point.radiusMeters)}. Dekati lokasi lalu coba lagi.',
        );
        return;
      }

      final String? photoPath = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          builder: (_) => AttendanceCameraScreen(
            locationName: match.point.name,
            radiusLabel: 'radius ${_meters(match.point.radiusMeters)}',
          ),
        ),
      );
      if (photoPath == null || !mounted) {
        setState(() => _busy = false);
        return;
      }

      // Bandingkan wajah selfie dengan foto profil (tflite embedding).
      setState(() => _faceVerifying = true);
      FaceVerificationResult face;
      try {
        face = await FaceVerificationService.instance.verify(
          selfiePath: photoPath,
        );
      } finally {
        if (mounted) setState(() => _faceVerifying = false);
      }
      if (!mounted) return;
      if (face.blocked) {
        setState(() => _busy = false);
        await _notice(
          icon: face.status == FaceMatchStatus.noProfilePhoto
              ? Icons.account_circle_outlined
              : Icons.face_retouching_off_rounded,
          tone: StarsPalette.absent,
          title: face.status == FaceMatchStatus.noProfilePhoto
              ? 'Foto profil belum ada'
              : 'Wajah tidak cocok',
          message:
              face.message ??
              'Wajah tidak dapat diverifikasi. Ambil ulang foto selfie.',
        );
        return;
      }

      String? selfieKey;
      try {
        selfieKey = await AttendanceService.instance.uploadSelfie(photoPath);
      } catch (error) {
        if (!mounted) return;
        setState(() => _busy = false);
        await _notice(
          icon: Icons.cloud_off_rounded,
          tone: StarsPalette.absent,
          title: 'Foto gagal diunggah',
          message: attendanceErrorMessage(error),
        );
        return;
      }
      if (!mounted) return;

      final AttendanceRecord record = await AttendanceService.instance.clockIn(
        context: attendance,
        point: match.point,
        position: position,
        selfieKey: selfieKey,
      );
      await AppPreferences.instance.mediumImpact();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _context = AttendanceContext(
          today: attendance.today,
          employeeId: attendance.employeeId,
          shiftId: attendance.shiftId,
          record: record,
          points: attendance.points,
        );
      });
      final String clock = record.clockInAt == null
          ? '—'
          : formatClockWib(record.clockInAt!);
      final String faceNote = face.matched ? ' ${face.message}' : '';
      await _notice(
        icon: Icons.check_circle_rounded,
        tone: StarsPalette.present,
        title: 'Absensi tercatat',
        message: record.isLate
            ? 'Masuk pukul $clock WIB dan tercatat terlambat '
                  '${record.lateMinutes} menit. Foto selfie tersimpan.$faceNote'
            : 'Masuk pukul $clock WIB. Foto selfie tersimpan dan rekap '
                  'dashboard web ikut diperbarui.$faceNote',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await _notice(
        icon: Icons.error_outline_rounded,
        tone: StarsPalette.absent,
        title: 'Absensi gagal',
        message: attendanceErrorMessage(error),
      );
    }
  }

  Future<void> _clockOut() async {
    final AttendanceContext? attendance = _context;
    if (attendance == null || _busy) return;
    setState(() => _busy = true);
    try {
      // Foto timestamp pulang: slot kedua dalam satu hari (masuk + pulang).
      final String? photoPath = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          builder: (_) => AttendanceCameraScreen(
            locationName: _match?.point.name ?? 'Lokasi absen',
            radiusLabel: 'foto timestamp pulang',
          ),
        ),
      );
      if (photoPath == null || !mounted) {
        setState(() => _busy = false);
        return;
      }

      String? selfieKey;
      try {
        selfieKey = await AttendanceService.instance.uploadSelfie(photoPath);
      } catch (error) {
        if (!mounted) return;
        setState(() => _busy = false);
        await _notice(
          icon: Icons.cloud_off_rounded,
          tone: StarsPalette.absent,
          title: 'Foto pulang gagal diunggah',
          message: attendanceErrorMessage(error),
        );
        return;
      }
      if (!mounted) return;

      final AttendanceRecord record = await AttendanceService.instance.clockOut(
        employeeId: attendance.employeeId,
        workDate: attendance.today,
        selfieKey: selfieKey,
      );
      await AppPreferences.instance.mediumImpact();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _context = AttendanceContext(
          today: attendance.today,
          employeeId: attendance.employeeId,
          shiftId: attendance.shiftId,
          record: record,
          points: attendance.points,
        );
      });
      await _notice(
        icon: Icons.check_circle_rounded,
        tone: StarsPalette.present,
        title: 'Absen pulang tercatat',
        message: record.clockOutAt == null
            ? 'Presensi pulang tersimpan.'
            : 'Pulang pukul ${formatClockWib(record.clockOutAt!)} WIB. '
                  'Foto timestamp pulang tersimpan. Terima kasih, selamat beristirahat.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await _notice(
        icon: Icons.error_outline_rounded,
        tone: StarsPalette.absent,
        title: 'Absen pulang gagal',
        message: attendanceErrorMessage(error),
      );
    }
  }

  String _meters(double value) {
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)} km';
    }
    return '±${value.round()} m';
  }

  Future<void> _notice({
    required IconData icon,
    required Color tone,
    required String title,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) => _AttendanceNotice(
        icon: icon,
        tone: tone,
        title: title,
        message: message,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AttendanceContext? context = _context;
    final AttendanceRecord? record = context?.record;
    final DateTime now = DateTime.now();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 132),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('ABSENSI KARYAWAN', style: StarsText.overline),
                      SizedBox(height: 7),
                      Text('Absensi', style: StarsText.display),
                    ],
                  ),
                ),
                _DateChip(date: now),
              ],
            ),
            const SizedBox(height: 18),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _ErrorPanel(message: _error!, onRetry: _load)
            else if (context == null)
              _ErrorPanel(
                message:
                    'Data absensi belum tersedia. Tarik ke bawah atau tekan '
                    'tombol di bawah untuk memuat ulang.',
                onRetry: _load,
              )
            else ...<Widget>[
              _StatusCard(record: record),
              const SizedBox(height: 16),
              _LocationCard(
                match: _match,
                points: context.points,
                position: _position,
                locating: _locating,
                error: _locationError,
                onRefresh: _refreshLocation,
              ),
              if (_faceModelReady) ...<Widget>[
                const SizedBox(height: 12),
                _FaceStatusCard(checking: _faceVerifying),
              ],
              const SizedBox(height: 18),
              if (record == null)
                ChromeButton(
                  label: _faceVerifying
                      ? 'Menyamakan wajah...'
                      : _busy
                      ? 'Memproses absensi...'
                      : 'Absen masuk dengan kamera',
                  icon: _busy ? null : Icons.camera_front_rounded,
                  onPressed: _busy ? null : _clockIn,
                  height: 52,
                )
              else if (!record.hasClockOut)
                ChromeButton(
                  label: _busy ? 'Menyimpan...' : 'Absen pulang',
                  icon: _busy ? null : Icons.logout_rounded,
                  onPressed: _busy ? null : _clockOut,
                  height: 52,
                )
              else
                StarsCard(
                  radius: 16,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: StarsPalette.present,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Presensi hari ini lengkap. Sampai jumpa besok.',
                          style: StarsText.body.copyWith(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 13,
                    color: StarsPalette.inkFaint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Foto dan koordinat dikirim ke server ERP. Absensi di luar '
                      'radius titik shift ditolak oleh server, bukan hanya oleh '
                      'aplikasi.',
                      style: StarsText.label.copyWith(
                        fontSize: 10.5,
                        height: 1.5,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.record});

  final AttendanceRecord? record;

  String _time(DateTime? value) {
    if (value == null) return '—';
    return formatClockWib(value);
  }

  String get _statusLabel {
    final AttendanceRecord? row = record;
    if (row == null) return 'BELUM ABSEN';
    if (row.isLate) return 'TERLAMBAT';
    return 'HADIR';
  }

  @override
  Widget build(BuildContext context) {
    final AttendanceRecord? row = record;
    final bool done = row != null;
    final Color tone = row == null
        ? StarsPalette.primary
        : row.isLate
        ? StarsPalette.late
        : StarsPalette.present;

    return StarsCard(
      radius: 22,
      padding: const EdgeInsets.all(18),
      gradient: done
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Color(0xFFE9F9EF), Color(0xFFF7FBF8)],
            )
          : StarsPalette.origamiSoft,
      borderGradient: done
          ? const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Colors.white, Color(0xFFCDEFD9)],
            )
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Colors.white, Color(0xFFDCE7FF)],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1118),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: tone.withValues(alpha: 0.35)),
                ),
                child: Icon(
                  done
                      ? Icons.verified_user_rounded
                      : Icons.camera_front_rounded,
                  size: 23,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      done ? 'PRESENSI HARI INI' : 'ABSENSI SAYA',
                      style: StarsText.overline.copyWith(color: tone),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      done
                          ? 'Masuk ${_time(record?.clockInAt)} WIB'
                          : 'Belum absen hari ini',
                      style: StarsText.headline.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      done
                          ? formatLongDate(record?.clockInAt ?? DateTime.now())
                          : 'Absen dengan kamera dan lokasi titik shift.',
                      style: StarsText.label.copyWith(
                        fontSize: 10.5,
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(label: _statusLabel, color: tone, dense: true),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _TimeBox(label: 'Masuk', value: _time(row?.clockInAt)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TimeBox(label: 'Pulang', value: _time(row?.clockOutAt)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _PhotoChip(
                label: 'Foto masuk',
                done: row?.hasClockInPhoto ?? false,
              ),
              const SizedBox(width: 8),
              _PhotoChip(
                label: 'Foto pulang',
                done: row?.hasClockOutPhoto ?? false,
              ),
              const Spacer(),
              Text(
                'Foto timestamp 2× sehari',
                style: StarsText.label.copyWith(
                  fontSize: 9,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Column(
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: StarsText.overline.copyWith(
              fontSize: 8,
              color: StarsPalette.inkFaint,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: StarsText.mono.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _PhotoChip extends StatelessWidget {
  const _PhotoChip({required this.label, required this.done});

  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final Color tone = done ? StarsPalette.present : StarsPalette.inkFaint;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            done ? Icons.photo_camera_rounded : Icons.no_photography_rounded,
            size: 12,
            color: tone,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: StarsText.label.copyWith(
              fontSize: 9.5,
              color: tone,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.match,
    required this.points,
    required this.position,
    required this.locating,
    required this.error,
    required this.onRefresh,
  });

  final AttendancePointMatch? match;
  final List<AttendancePoint> points;
  final Position? position;
  final bool locating;
  final String? error;
  final Future<void> Function() onRefresh;

  String _meters(double value) {
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)} km';
    }
    return '±${value.round()} m';
  }

  @override
  Widget build(BuildContext context) {
    final AttendancePointMatch? nearest = match;
    final bool inside = nearest?.inside ?? false;
    final Color tone = nearest == null
        ? StarsPalette.inkMuted
        : inside
        ? StarsPalette.present
        : StarsPalette.absent;

    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  points.isEmpty
                      ? Icons.location_off_rounded
                      : Icons.my_location_rounded,
                  size: 17,
                  color: tone,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'TITIK ABSENSI',
                      style: StarsText.overline.copyWith(fontSize: 9),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      points.isEmpty
                          ? 'Belum ada titik absensi'
                          : nearest?.point.name ?? 'Membaca lokasi...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.title.copyWith(fontSize: 13.5),
                    ),
                  ],
                ),
              ),
              if (points.isNotEmpty)
                locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : StatusBadge(
                        label: inside ? 'Dalam radius' : 'Di luar radius',
                        color: tone,
                        dense: true,
                      ),
            ],
          ),
          if (points.isEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'HRD belum mengatur titik absensi untuk shift Anda. Absensi '
              'kamera tidak dapat dilakukan sebelum titik dipasang.',
              style: StarsText.body.copyWith(fontSize: 11.5, height: 1.55),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 11),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    nearest == null
                        ? 'Menunggu posisi perangkat.'
                        : '${_meters(nearest.distanceMeters)} dari titik · '
                              'radius ${_meters(nearest.point.radiusMeters)}',
                    style: StarsText.body.copyWith(fontSize: 11.5),
                  ),
                ),
                TextButton(
                  onPressed: locating ? null : () => onRefresh(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Perbarui'),
                ),
              ],
            ),
            if (position != null)
              Text(
                'Akurasi GPS ±${position!.accuracy.round()} m'
                '${position!.isMocked ? ' · lokasi palsu terdeteksi' : ''}',
                style: StarsText.label.copyWith(
                  fontSize: 10,
                  color: position!.isMocked
                      ? StarsPalette.absent
                      : StarsPalette.inkFaint,
                ),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 14,
                      color: StarsPalette.late,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        error!,
                        style: StarsText.label.copyWith(
                          fontSize: 10.5,
                          height: 1.45,
                          color: StarsPalette.late,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (points.length > 1) ...<Widget>[
              const SizedBox(height: 10),
              const Hairline(),
              const SizedBox(height: 8),
              Text(
                '${points.length} titik absensi shift',
                style: StarsText.overline.copyWith(fontSize: 8.5),
              ),
              const SizedBox(height: 6),
              for (final AttendancePoint point in points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        point.id == nearest?.point.id
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 13,
                        color: point.id == nearest?.point.id
                            ? StarsPalette.primary
                            : StarsPalette.inkFaint,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          point.regionName == null
                              ? point.name
                              : '${point.name} · ${point.regionName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: StarsText.label.copyWith(
                            fontSize: 10.5,
                            color: StarsPalette.inkMuted,
                          ),
                        ),
                      ),
                      Text(
                        _meters(point.radiusMeters),
                        style: StarsText.label.copyWith(
                          fontSize: 9.5,
                          color: StarsPalette.inkFaint,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _FaceStatusCard extends StatelessWidget {
  const _FaceStatusCard({required this.checking});

  final bool checking;

  @override
  Widget build(BuildContext context) {
    const Color tone = StarsPalette.primary;
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.face_rounded, size: 18, color: tone),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Verifikasi wajah',
                  style: StarsText.title.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  checking
                      ? 'Mencocokkan selfie dengan foto profil...'
                      : 'Aktif · selfie wajib cocok dengan foto profil',
                  style: StarsText.label.copyWith(
                    fontSize: 10,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          checking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const StatusBadge(
                  label: 'Aktif',
                  color: StarsPalette.present,
                  dense: true,
                ),
        ],
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: StarsPalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.calendar_today_rounded,
                size: 12,
                color: StarsPalette.inkFaint,
              ),
              const SizedBox(width: 7),
              Text(
                formatShortDate(toWib(date)),
                style: StarsText.label.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${formatClockWibSeconds(date)} WIB',
            style: StarsText.mono.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: StarsPalette.primaryDeep,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  bool get _staleServer =>
      message.contains('versi lama') || message.contains('NOT_FOUND');

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
      child: Column(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: StarsPalette.absent.withValues(alpha: 0.10),
              border: Border.all(
                color: StarsPalette.absent.withValues(alpha: 0.22),
              ),
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              size: 26,
              color: StarsPalette.absent,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Absensi belum bisa dimuat',
            textAlign: TextAlign.center,
            style: StarsText.headline.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: StarsText.body.copyWith(
              fontSize: 12,
              height: 1.55,
              color: StarsPalette.inkMuted,
            ),
          ),
          if (_staleServer) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: StarsPalette.surfaceSunken,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: StarsPalette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'SERVER API',
                    style: StarsText.overline.copyWith(fontSize: 7.5),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    ApiConfig.selectedServer.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.mono.copyWith(fontSize: 10.5),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ChromeButton(
            label: 'Coba lagi',
            icon: Icons.refresh_rounded,
            onPressed: () => onRetry(),
            height: 46,
          ),
          const SizedBox(height: 6),
          Text(
            'Tarik ke bawah pada layar untuk memuat ulang.',
            style: StarsText.label.copyWith(
              fontSize: 10,
              color: StarsPalette.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceNotice extends StatelessWidget {
  const _AttendanceNotice({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color tone;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
        decoration: BoxDecoration(
          color: StarsPalette.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white, width: 1.5),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: tone.withValues(alpha: 0.24),
              blurRadius: 34,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[Colors.white, tone.withValues(alpha: 0.18)],
                ),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Icon(icon, size: 26, color: tone),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: StarsText.headline.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: StarsText.body.copyWith(
                fontSize: 12,
                height: 1.6,
                color: StarsPalette.inkMuted,
              ),
            ),
            const SizedBox(height: 14),
            ChromeButton(
              label: 'Mengerti',
              onPressed: () => Navigator.of(context).pop(),
              height: 44,
            ),
          ],
        ),
      ),
    );
  }
}
