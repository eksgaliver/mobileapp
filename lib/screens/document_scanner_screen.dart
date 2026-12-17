import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/document_scanner_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Camera-driven document scanner. The actual capture UI is ML Kit's Google
/// Play services scanner; this screen launches it and shows the corrected,
/// filtered result like a scanned page.
class DocumentScannerScreen extends StatefulWidget {
  const DocumentScannerScreen({super.key, this.returnOnCapture = false});

  /// true = begitu dokumen selesai dipindai, layar langsung ditutup dan
  /// mengembalikan [ScannedDocument] ke pemanggil (dipakai unggah SPB).
  final bool returnOnCapture;

  @override
  State<DocumentScannerScreen> createState() => _DocumentScannerScreenState();
}

class _DocumentScannerScreenState extends State<DocumentScannerScreen> {
  final List<ScannedDocument> _scans = <ScannedDocument>[];
  bool _busy = false;
  String? _message;

  bool get _supported => DocumentScannerService.instance.isSupported;

  Future<void> _scan() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });

    final ScanResult result = await DocumentScannerService.instance.scan();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.message;
      if (result.document != null) _scans.insert(0, result.document!);
    });
    if (widget.returnOnCapture && result.document != null) {
      Navigator.of(context).pop(result.document);
    }
  }

  Future<void> _openPreview(ScannedDocument document) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _ScanPreview(document: document)),
    );
  }

  Future<void> _copy(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$label disalin.')));
  }

  void _remove(String id) =>
      setState(() => _scans.removeWhere((ScannedDocument s) => s.id == id));

  void _clear() => setState(() {
    _scans.clear();
    _message = null;
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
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
                        Text('PERANGKAT', style: StarsText.overline),
                        SizedBox(height: 6),
                        Text('Pemindai Dokumen', style: StarsText.display),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _ScannerHero(
                supported: _supported,
                busy: _busy,
                message: _message,
                onTap: _scan,
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Hasil pindai',
                eyebrow: _scans.isEmpty
                    ? 'Belum ada dokumen'
                    : '${_scans.length} dokumen',
                trailing: _scans.isEmpty
                    ? null
                    : TextButton(
                        onPressed: _clear,
                        child: const Text('Bersihkan'),
                      ),
              ),
              if (_scans.isEmpty)
                const _EmptyScans()
              else
                for (final ScannedDocument document in _scans)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _ScanCard(
                      document: document,
                      onView: () => _openPreview(document),
                      onCopy: _copy,
                      onRemove: () => _remove(document.id),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannerHero extends StatelessWidget {
  const _ScannerHero({
    required this.supported,
    required this.busy,
    required this.message,
    required this.onTap,
  });

  final bool supported;
  final bool busy;
  final String? message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 22,
      padding: const EdgeInsets.all(20),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF7F9FE)],
      ),
      borderGradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Colors.white, Color(0xFFDCE7FF)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: StarsPalette.sheen,
                  border: Border.all(color: StarsPalette.borderStrong),
                ),
                child: const Icon(
                  Icons.document_scanner_rounded,
                  size: 26,
                  color: StarsPalette.silver,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Arahkan kamera ke dokumen', style: StarsText.title),
                    SizedBox(height: 4),
                    Text(
                      'Tepi halaman dikenali otomatis, lalu dipotong, '
                      'diluruskan, dan dirapikan seperti hasil scan.',
                      style: StarsText.label,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: supported && !busy ? onTap : null,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.photo_camera_rounded),
            label: Text(busy ? 'Memproses…' : 'Mulai pindai'),
          ),
          if (!supported) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'Pemindai dokumen membutuhkan Android dengan Google Play '
              'Services.',
              style: StarsText.label.copyWith(color: StarsPalette.late),
            ),
          ] else if (message != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              message!,
              style: StarsText.label.copyWith(color: StarsPalette.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScanCard extends StatelessWidget {
  const _ScanCard({
    required this.document,
    required this.onView,
    required this.onCopy,
    required this.onRemove,
  });

  final ScannedDocument document;
  final VoidCallback onView;
  final void Function(String value, String label) onCopy;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final String? preview = document.previewPath;
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      onTap: onView,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _PageThumb(path: preview, width: 74, height: 96, onTap: onView),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Dokumen ${document.label}', style: StarsText.title),
                const SizedBox(height: 4),
                Text(
                  _clock(document.scannedAt),
                  style: StarsText.label.copyWith(color: StarsPalette.inkFaint),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (document.hasPdf)
                      const StatusBadge(
                        label: 'PDF',
                        color: StarsPalette.chromeMid,
                        dense: true,
                        icon: Icons.picture_as_pdf_rounded,
                      ),
                    GhostIconButton(
                      icon: Icons.visibility_rounded,
                      size: 34,
                      onPressed: onView,
                    ),
                    GhostIconButton(
                      icon: Icons.copy_rounded,
                      size: 34,
                      onPressed: preview == null
                          ? null
                          : () => onCopy(preview, 'Lokasi halaman'),
                    ),
                    GhostIconButton(
                      icon: Icons.delete_outline_rounded,
                      size: 34,
                      onPressed: onRemove,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _clock(DateTime time) =>
      '${time.day.toString().padLeft(2, '0')}/'
      '${time.month.toString().padLeft(2, '0')} · '
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';
}

class _PageThumb extends StatelessWidget {
  const _PageThumb({
    required this.path,
    required this.width,
    required this.height,
    this.onTap,
  });

  final String? path;
  final double width;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: StarsPalette.border),
        ),
        child: path == null
            ? const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  color: StarsPalette.inkFaint,
                  size: 22,
                ),
              )
            : Image.file(
                File(path!),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: StarsPalette.inkFaint,
                    size: 22,
                  ),
                ),
              ),
      ),
    );
  }
}

class _EmptyScans extends StatelessWidget {
  const _EmptyScans();

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 18),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.photo_library_outlined,
            size: 30,
            color: StarsPalette.inkFaint,
          ),
          const SizedBox(height: 12),
          const Text('Belum ada hasil pindai', style: StarsText.title),
          const SizedBox(height: 6),
          Text(
            'Tekan "Mulai pindai", arahkan ke dokumen, dan halaman yang '
            'sudah dirapikan akan muncul di sini.',
            textAlign: TextAlign.center,
            style: StarsText.label.copyWith(color: StarsPalette.inkMuted),
          ),
        ],
      ),
    );
  }
}

/// Full-screen, zoomable preview of one scanned document's pages.
class _ScanPreview extends StatefulWidget {
  const _ScanPreview({required this.document});

  final ScannedDocument document;

  @override
  State<_ScanPreview> createState() => _ScanPreviewState();
}

class _ScanPreviewState extends State<_ScanPreview> {
  late final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Lokasi halaman disalin.')));
  }

  @override
  Widget build(BuildContext context) {
    final List<String> pages = widget.document.pages;
    if (pages.isEmpty) {
      return Scaffold(
        backgroundColor: StarsPalette.voidBlack,
        appBar: AppBar(
          backgroundColor: StarsPalette.voidBlack,
          foregroundColor: StarsPalette.ink,
          title: const Text('Pratinjau'),
        ),
        body: const Center(child: Text('Tidak ada halaman untuk ditampilkan.')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: StarsPalette.voidBlack,
        foregroundColor: StarsPalette.ink,
        title: Text('Halaman ${_page + 1} dari ${pages.length}'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.copy_rounded),
            onPressed: () => _copy(pages[_page]),
            tooltip: 'Salin lokasi',
          ),
        ],
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: pages.length,
        onPageChanged: (int index) => setState(() => _page = index),
        itemBuilder: (BuildContext context, int index) {
          return InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: Image.file(
                File(pages[index]),
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: StarsPalette.inkFaint,
                      size: 40,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
