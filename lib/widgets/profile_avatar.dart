import 'package:material_ui/material_ui.dart';

import '../core/profile_photo.dart';
import '../core/theme.dart';

/// Avatar karyawan: foto profil asli bila tersedia, inisial bila belum ada.
///
/// Foto diambil dari bucket privat lewat presigned URL, jadi widget ini hanya
/// memuat `Image.network(url)` tanpa header Authorization.
class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.initials,
    this.photoKey,
    this.size = 46,
    this.circle = false,
    this.statusColor,
  });

  final String initials;

  /// Bucket key (`employees/...`) atau path API `/people/employees/photo/...`.
  final String? photoKey;
  final double size;
  final bool circle;
  final Color? statusColor;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  String? _url;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoKey != widget.photoKey) _resolve();
  }

  Future<void> _resolve() async {
    final String? key = widget.photoKey;
    if (key == null || key.trim().isEmpty) {
      if (mounted) setState(() => _url = null);
      return;
    }
    final String? url = await ProfilePhotoService.instance.urlFor(key);
    if (!mounted || widget.photoKey != key) return;
    setState(() => _url = url);
  }

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(
      widget.circle ? widget.size / 2 : widget.size * 0.32,
    );
    final Widget fallback = Container(
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF0A84FF), Color(0xFF5E5CE6)],
        ),
        border: Border.all(color: Colors.white),
      ),
      child: Text(
        widget.initials,
        style: TextStyle(
          fontSize: widget.size * 0.34,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: Colors.white,
        ),
      ),
    );

    final String? url = _url;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          if (url == null)
            fallback
          else
            ClipRRect(
              borderRadius: radius,
              child: Image.network(
                url,
                width: widget.size,
                height: widget.size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                frameBuilder:
                    (
                      BuildContext context,
                      Widget child,
                      int? frame,
                      bool wasSynchronouslyLoaded,
                    ) {
                      if (wasSynchronouslyLoaded || frame != null) return child;
                      return fallback;
                    },
                errorBuilder: (_, _, _) => fallback,
              ),
            ),
          if (widget.statusColor != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: widget.size * 0.30,
                height: widget.size * 0.30,
                decoration: BoxDecoration(
                  color: widget.statusColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: StarsPalette.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
