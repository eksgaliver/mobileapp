import 'dart:async';

import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_preferences.dart';
import '../core/theme.dart';

/// Kamera absensi milik aplikasi: pratinjau langsung, panduan wajah, dan
/// timestamp yang ikut membeku di dalam foto. Mengembalikan path foto.
class AttendanceCameraScreen extends StatefulWidget {
  const AttendanceCameraScreen({
    super.key,
    required this.locationName,
    required this.radiusLabel,
  });

  final String locationName;
  final String radiusLabel;

  @override
  State<AttendanceCameraScreen> createState() => _AttendanceCameraScreenState();
}

class _AttendanceCameraScreenState extends State<AttendanceCameraScreen>
    with WidgetsBindingObserver {
  List<CameraDescription> _cameras = const <CameraDescription>[];
  CameraController? _controller;
  int _cameraIndex = 0;
  bool _capturing = false;
  String? _error;
  late DateTime _now;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _now = DateTime.now();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller = null;
      unawaited(controller.dispose());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_start());
    }
  }

  Future<void> _start() async {
    setState(() {
      _error = null;
    });
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        throw StateError('no_camera');
      }
      final int front = _cameras.indexWhere(
        (CameraDescription camera) =>
            camera.lensDirection == CameraLensDirection.front,
      );
      if (front >= 0) _cameraIndex = front;
      await _open(_cameraIndex);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Kamera tidak dapat dibuka. Periksa izin kamera aplikasi.';
      });
    }
  }

  Future<void> _open(int index) async {
    final CameraController? previous = _controller;
    _controller = null;
    await previous?.dispose();

    final CameraController controller = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: false,
    );
    try {
      await controller.initialize();
      // Beberapa perangkat mempertahankan zoom digital dari sesi sebelumnya.
      // Paksa ke level minimum supaya wajah tidak tampil terlalu dekat.
      try {
        final double minZoom = await controller.getMinZoomLevel();
        await controller.setZoomLevel(minZoom);
      } catch (_) {
        // Perangkat tidak mendukung zoom: abaikan.
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _cameraIndex = index;
        _error = null;
      });
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _error = 'Kamera tidak dapat dibuka. Periksa izin kamera aplikasi.';
      });
    }
  }

  Future<void> _flip() async {
    if (_cameras.length < 2 || _capturing) return;
    final int next = (_cameraIndex + 1) % _cameras.length;
    await _open(next);
  }

  Future<void> _capture() async {
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }
    setState(() => _capturing = true);
    try {
      final XFile photo = await controller.takePicture();
      await AppPreferences.instance.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop<String>(photo.path);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'Gagal mengambil foto. Coba lagi.';
      });
    }
  }

  /// Cadangan bila plugin kamera tidak tersedia (mis. perangkat tanpa API 21).
  Future<void> _systemCamera() async {
    final XFile? photo = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      imageQuality: 72,
      maxWidth: 1440,
      requestFullMetadata: false,
    );
    if (photo != null && mounted) {
      Navigator.of(context).pop<String>(photo.path);
    }
  }

  String get _clockText {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(_now.hour)}.${two(_now.minute)}.${two(_now.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final CameraController? controller = _controller;
    final bool ready = controller != null && controller.value.isInitialized;

    return Scaffold(
      backgroundColor: const Color(0xFF05060A),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (ready)
            _Preview(controller: controller)
          else
            const Center(child: CircularProgressIndicator(color: Colors.white)),
          // Gelapkan tepi agar timestamp dan tombol tetap terbaca.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: 0.55),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                  ],
                  stops: const <double>[0, 0.22, 0.62, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: Row(
                    children: <Widget>[
                      _GlassIcon(
                        icon: Icons.close_rounded,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'ABSENSI KAMERA',
                              style: StarsText.overline.copyWith(
                                fontSize: 8.5,
                                letterSpacing: 1.6,
                                color: Colors.white.withValues(alpha: 0.72),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.locationName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StarsText.title.copyWith(
                                fontSize: 14,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_cameras.length > 1)
                        _GlassIcon(
                          icon: Icons.cameraswitch_rounded,
                          onPressed: _capturing ? null : _flip,
                        ),
                    ],
                  ),
                ),
                const Spacer(),
                // Panduan wajah.
                Container(
                  width: 236,
                  height: 312,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(118),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.9),
                      width: 2,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 30,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Wajah harus sama dengan foto profil',
                  style: StarsText.label.copyWith(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Text(
                    '$_clockText WIB · ${widget.radiusLabel}',
                    style: StarsText.mono.copyWith(
                      fontSize: 11,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Spacer(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      children: <Widget>[
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: StarsText.body.copyWith(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _start,
                          child: const Text('Coba buka kamera lagi'),
                        ),
                        TextButton(
                          onPressed: _systemCamera,
                          child: const Text('Pakai kamera sistem'),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: <Widget>[
                      _ShutterButton(
                        busy: _capturing || !ready,
                        onPressed: _capture,
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final Size? size = controller.value.previewSize;
    if (size == null) return const SizedBox.shrink();
    // CameraPreview sendiri sudah memutar frame sesuai orientasi perangkat.
    // Gunakan rasio portrait yang sama, lalu `contain` agar seluruh frame
    // terlihat. `cover` membuat sisi kiri/kanan terpotong dan wajah terlihat
    // seperti ter-zoom pada layar yang tinggi.
    final double previewAspect =
        MediaQuery.orientationOf(context) == Orientation.portrait
        ? 1 / controller.value.aspectRatio
        : controller.value.aspectRatio;
    return ColoredBox(
      color: Colors.black,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.center,
          child: SizedBox(
            width: 1000,
            height: 1000 / previewAspect,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onPressed,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          color: Colors.white.withValues(alpha: 0.16),
        ),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: busy ? 34 : 60,
            height: busy ? 34 : 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: busy ? Colors.white54 : Colors.white,
            ),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(9),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _GlassIcon extends StatelessWidget {
  const _GlassIcon({required this.icon, this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.36),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Icon(
          icon,
          size: 19,
          color: Colors.white.withValues(alpha: onPressed == null ? 0.4 : 1),
        ),
      ),
    );
  }
}
