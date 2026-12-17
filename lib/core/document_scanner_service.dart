import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

/// Outcome of a scan attempt, so the UI can label what just happened.
enum ScanStatus { saved, cancelled, unavailable, failed }

/// One finished scan: the corrected, filtered pages plus an optional PDF.
///
/// [pages] and [pdfPath] are absolute file paths written by ML Kit into the
/// app's cache directory, so they can be rendered with `Image.file` and shared
/// without any extra storage permission.
@immutable
class ScannedDocument {
  const ScannedDocument({
    required this.id,
    required this.pages,
    required this.pdfPath,
    required this.scannedAt,
  });

  final String id;
  final List<String> pages;
  final String? pdfPath;
  final DateTime scannedAt;

  int get pageCount => pages.length;

  bool get hasPdf => pdfPath != null && pdfPath!.isNotEmpty;

  String get label => pageCount == 1 ? '1 halaman' : '$pageCount halaman';

  /// First page that actually exists on disk, used for the thumbnail.
  String? get previewPath {
    for (final String path in pages) {
      if (File(path).existsSync()) return path;
    }
    return pages.isNotEmpty ? pages.first : null;
  }
}

/// Result wrapper returned by [DocumentScannerService.scan].
@immutable
class ScanResult {
  const ScanResult(this.status, {this.document, this.message});

  final ScanStatus status;
  final ScannedDocument? document;
  final String? message;

  bool get isSaved => status == ScanStatus.saved;
}

/// Thin wrapper over ML Kit's document scanner (Android, via Play services).
///
/// The heavy lifting — edge detection, perspective correction, and the
/// "clean scan" filters — happens in the Google Play services scanner UI this
/// plugin launches. No camera permission is requested by the app because the
/// scanner runs under Play services' own permission.
final class DocumentScannerService {
  static final DocumentScannerService instance = DocumentScannerService._();

  DocumentScannerService._();

  /// The scanner UI ships through Google Play services and is Android-only.
  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Starts a scan session and returns the digitised document, if any.
  ///
  /// [pageLimit] caps how many pages the user may capture in one session and
  /// [pdf] additionally produces a multi-page PDF beside the JPEG pages.
  Future<ScanResult> scan({
    int pageLimit = 5,
    bool pdf = true,
    bool galleryImport = true,
  }) async {
    if (!isSupported) {
      return const ScanResult(
        ScanStatus.unavailable,
        message:
            'Pemindai dokumen hanya tersedia di Android melalui Google Play '
            'Services.',
      );
    }

    final Set<DocumentFormat> formats = <DocumentFormat>{
      DocumentFormat.jpeg,
      if (pdf) DocumentFormat.pdf,
    };

    final DocumentScanner scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: formats,
        mode: ScannerMode.full,
        pageLimit: pageLimit.clamp(1, 100),
        isGalleryImport: galleryImport,
      ),
    );

    try {
      final DocumentScanningResult result = await scanner.scanDocument();
      final List<String> pages = <String>[
        ...?result.images?.where((String path) => path.isNotEmpty),
      ];
      final String? pdfPath = result.pdf?.uri;

      if (pages.isEmpty && pdfPath == null) {
        return const ScanResult(
          ScanStatus.cancelled,
          message: 'Tidak ada dokumen yang diambil.',
        );
      }

      return ScanResult(
        ScanStatus.saved,
        document: ScannedDocument(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          pages: List<String>.unmodifiable(pages),
          pdfPath: pdfPath,
          scannedAt: DateTime.now(),
        ),
      );
    } on PlatformException catch (error) {
      final String message = (error.message ?? error.code).toLowerCase();
      if (message.contains('cancel')) {
        return const ScanResult(
          ScanStatus.cancelled,
          message: 'Pemindaian dibatalkan.',
        );
      }
      if (message.contains('failed to start')) {
        return const ScanResult(
          ScanStatus.unavailable,
          message:
              'Pemindai tidak dapat dimulai. Pastikan Google Play Services '
              'di perangkat ini mutakhir.',
        );
      }
      return ScanResult(
        ScanStatus.failed,
        message: 'Pemindaian gagal: ${error.message ?? error.code}',
      );
    } catch (error) {
      return ScanResult(ScanStatus.failed, message: 'Pemindaian gagal: $error');
    } finally {
      try {
        await scanner.close();
      } on PlatformException {
        // Closing is best-effort; the scanner may already be released.
      }
    }
  }
}
