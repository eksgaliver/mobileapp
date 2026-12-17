import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/api_config.dart';
import '../core/company_brand.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Struktur organisasi read-only dimuat dari halaman publik web di server
/// utama. Satu sumber data untuk web dan APK, jadi bentuk bagannya selalu sama.
class StrukturScreen extends StatefulWidget {
  const StrukturScreen({super.key});

  @override
  State<StrukturScreen> createState() => _StrukturScreenState();
}

class _StrukturScreenState extends State<StrukturScreen> {
  late final WebViewController _controller;
  late final String _url;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _url = ApiConfig.publicStructureUrl(
      companyCode: CompanyBrandStore.instance.brand?.code,
    );
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(StarsPalette.voidBlack)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) => _setLoading(true),
          onPageFinished: (String url) => _setLoading(false),
          onWebResourceError: (WebResourceError error) {
            // Gagal memuat aset kecil tidak boleh menutupi bagan yang tampil.
            if (error.isForMainFrame == false) return;
            if (!mounted) return;
            setState(() {
              _loading = false;
              _error = error.description.isEmpty
                  ? 'Halaman struktur tidak dapat dibuka.'
                  : error.description;
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(_url));
  }

  void _setLoading(bool value) {
    if (!mounted) return;
    setState(() {
      _loading = value;
      if (value) _error = null;
    });
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                child: Row(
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
                          Text('KARYAWAN', style: StarsText.overline),
                          SizedBox(height: 6),
                          Text('Struktur organisasi', style: StarsText.display),
                        ],
                      ),
                    ),
                    GhostIconButton(
                      icon: Icons.refresh_rounded,
                      onPressed: _reload,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: StarsPalette.border),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          WebViewWidget(controller: _controller),
                          if (_loading && _error == null)
                            const ColoredBox(
                              color: Colors.white,
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          if (_error != null)
                            _LoadError(
                              message: _error!,
                              url: _url,
                              onRetry: _reload,
                            ),
                        ],
                      ),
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

/// Tampilan gagal muat: jelaskan sumbernya dan sediakan tombol coba lagi.
class _LoadError extends StatelessWidget {
  const _LoadError({
    required this.message,
    required this.url,
    required this.onRetry,
  });

  final String message;
  final String url;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.cloud_off_rounded,
                size: 42,
                color: StarsPalette.inkFaint,
              ),
              const SizedBox(height: 12),
              Text('Struktur tidak dapat dimuat', style: StarsText.title),
              const SizedBox(height: 6),
              Text(
                'Periksa koneksi ke server utama, lalu coba lagi.',
                textAlign: TextAlign.center,
                style: StarsText.body.copyWith(
                  fontSize: 12,
                  color: StarsPalette.inkMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                url,
                textAlign: TextAlign.center,
                style: StarsText.mono.copyWith(
                  fontSize: 9.5,
                  color: StarsPalette.inkFaint,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => onRetry(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Coba lagi'),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: StarsText.label.copyWith(
                  fontSize: 10,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
