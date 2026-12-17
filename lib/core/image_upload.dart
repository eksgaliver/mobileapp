import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Kompres foto sebelum diunggah agar hemat kuota: sisi terpanjang maksimal
/// [maxSide] piksel dan kualitas JPEG [quality]. File asli dipakai bila
/// kompresi gagal atau ukurannya sudah kecil.
Future<String> prepareImageForUpload(
  String path, {
  int maxSide = 1600,
  int quality = 82,
}) async {
  try {
    final File source = File(path);
    if (!await source.exists()) return path;
    if (await source.length() < 200 * 1024) return path;
    final Uint8List bytes = await source.readAsBytes();
    final Uint8List? compressed = await Isolate.run(
      () => _compressJpeg(bytes, maxSide, quality),
    );
    if (compressed == null) return path;
    final Directory dir = await getTemporaryDirectory();
    final File out = File(
      '${dir.path}${Platform.pathSeparator}'
      'upload_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await out.writeAsBytes(compressed, flush: true);
    return out.path;
  } catch (_) {
    return path;
  }
}

/// Hapus file sementara hasil kompresi; file asli tidak disentuh.
Future<void> discardPreparedImage(String original, String prepared) async {
  if (original == prepared) return;
  try {
    await File(prepared).delete();
  } catch (_) {
    // File sementara bisa hilang kapan saja; bukan error.
  }
}

Uint8List? _compressJpeg(Uint8List bytes, int maxSide, int quality) {
  final img.Image? decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  img.Image image = decoded;
  final int longest = image.width >= image.height ? image.width : image.height;
  if (longest > maxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxSide)
        : img.copyResize(image, height: maxSide);
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}