import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/connectivity_service.dart';
import '../core/theme.dart';

/// Spanduk status koneksi di atas seluruh layar: merah saat offline dengan
/// teks "menyambung ulang otomatis", lalu hijau singkat "Kembali online"
/// begitu sinyal pulih. Ketuk spanduk saat offline untuk probe manual.
class ConnectivityBannerHost extends StatefulWidget {
  const ConnectivityBannerHost({super.key, required this.child});

  final Widget child;

  @override
  State<ConnectivityBannerHost> createState() => _ConnectivityBannerHostState();
}

class _ConnectivityBannerHostState extends State<ConnectivityBannerHost> {
  bool _offline = false;
  bool _recovered = false;
  Timer? _recoveredTimer;

  @override
  void initState() {
    super.initState();
    _offline = ConnectivityService.instance.isOffline;
    ConnectivityService.instance.addListener(_sync);
  }

  void _sync() {
    final bool offline = ConnectivityService.instance.isOffline;
    if (offline) {
      _recoveredTimer?.cancel();
      if (!_offline || _recovered) {
        setState(() {
          _offline = true;
          _recovered = false;
        });
      }
      return;
    }
    if (!_offline) return;
    setState(() {
      _offline = false;
      _recovered = true;
    });
    _recoveredTimer?.cancel();
    _recoveredTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _recovered = false);
    });
  }

  @override
  void dispose() {
    ConnectivityService.instance.removeListener(_sync);
    _recoveredTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool visible = _offline || _recovered;
    return Stack(
      children: <Widget>[
        widget.child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            ignoring: !_offline,
            child: SafeArea(
              bottom: false,
              child: AnimatedSlide(
                offset: visible ? Offset.zero : const Offset(0, -1.6),
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: GestureDetector(
                      onTap: _offline
                          ? () => unawaited(
                              ConnectivityService.instance.checkNow(),
                            )
                          : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _offline
                              ? StarsPalette.absent
                              : StarsPalette.present,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          children: <Widget>[
                            if (_offline)
                              const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            else
                              const Icon(
                                Icons.cloud_done_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _offline
                                    ? 'Tidak ada koneksi · menyambung ulang otomatis'
                                    : 'Kembali online',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: StarsText.label.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
