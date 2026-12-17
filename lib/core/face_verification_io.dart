import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'face_verification_types.dart';
import 'profile_photo.dart';
import 'profile_request.dart';

/// Verifikasi wajah absensi: bandingkan embedding selfie kamera dengan foto
/// profil karyawan.
///
/// - Model: `assets/models/mobilefacenet.tflite` (lihat README di folder itu).
/// - Deteksi & crop wajah: ML Kit face detection.
/// - Embedding: tflite_flutter; kemiripan memakai cosine similarity.
///
/// Bila model belum dipasang, [verify] menjawab [FaceMatchStatus.unavailable]
/// dan layar Absensi boleh melanjutkan tanpa verifikasi (status ditampilkan).
final class FaceVerificationService {
  FaceVerificationService._();

  static final FaceVerificationService instance = FaceVerificationService._();

  static const String modelAsset = 'assets/models/mobilefacenet.tflite';

  /// Ambang cosine similarity; di bawah ini dianggap wajah berbeda.
  static const double matchThreshold = 0.60;

  Interpreter? _interpreter;
  FaceDetector? _detector;
  bool? _modelAvailable;
  _FaceModelShape? _shape;
  final Map<String, List<double>> _profileEmbeddings = <String, List<double>>{};

  /// True bila file model ada dan interpreter berhasil dibuat.
  Future<bool> isModelAvailable() async => (await _ensureInterpreter()) != null;

  /// Dipanggil setelah foto profil berganti.
  void invalidateProfile([String? photo]) {
    if (photo == null) {
      _profileEmbeddings.clear();
    } else {
      _profileEmbeddings.remove(photo);
    }
  }

  Future<FaceVerificationResult> verify({required String selfiePath}) async {
    final Interpreter? interpreter = await _ensureInterpreter();
    if (interpreter == null) {
      return const FaceVerificationResult(
        status: FaceMatchStatus.unavailable,
        message:
            'Model verifikasi wajah belum dipasang di aplikasi. Absensi tetap '
            'bisa dilakukan, tetapi kecocokan wajah tidak diperiksa.',
      );
    }

    // Foto profil karyawan = pembanding, sama dengan yang dilihat HRD.
    final MyProfileBundle bundle;
    try {
      bundle = await fetchMyProfile();
    } catch (error) {
      return FaceVerificationResult(
        status: FaceMatchStatus.unavailable,
        message: 'Foto profil tidak dapat diambil: $error',
      );
    }
    final String? photoKey = bundle.profile.photo?.trim();
    if (photoKey == null || photoKey.isEmpty) {
      return const FaceVerificationResult(
        status: FaceMatchStatus.noProfilePhoto,
        message:
            'Foto profil Anda belum ada. Minta HRD mengunggah foto profil '
            'sebelum absen dengan kamera.',
      );
    }

    final Uint8List? selfieBytes = await _readFile(selfiePath);
    if (selfieBytes == null) {
      return const FaceVerificationResult(
        status: FaceMatchStatus.noFace,
        message: 'Foto selfie tidak dapat dibaca. Ambil ulang foto.',
      );
    }

    final List<double>? selfieEmbedding = await _embedding(
      interpreter,
      selfieBytes,
    );
    if (selfieEmbedding == null) {
      return const FaceVerificationResult(
        status: FaceMatchStatus.noFace,
        message:
            'Wajah tidak terdeteksi pada selfie. Posisikan wajah memenuhi '
            'bingkai lalu ambil ulang.',
      );
    }

    List<double>? profileEmbedding = _profileEmbeddings[photoKey];
    if (profileEmbedding == null) {
      final Uint8List? profileBytes = await _downloadProfilePhoto(photoKey);
      if (profileBytes == null) {
        return const FaceVerificationResult(
          status: FaceMatchStatus.unavailable,
          message:
              'Foto profil tidak dapat diunduh. Periksa koneksi lalu ulangi.',
        );
      }
      profileEmbedding = await _embedding(interpreter, profileBytes);
      if (profileEmbedding == null) {
        return const FaceVerificationResult(
          status: FaceMatchStatus.noFace,
          message:
              'Wajah tidak terdeteksi pada foto profil. Minta HRD mengganti '
              'foto profil dengan foto wajah yang jelas.',
        );
      }
      _profileEmbeddings[photoKey] = profileEmbedding;
    }

    final double similarity = _cosine(
      selfieEmbedding,
      profileEmbedding,
    ).clamp(0.0, 1.0).toDouble();
    final int percent = (similarity * 100).round();
    if (similarity >= matchThreshold) {
      return FaceVerificationResult(
        status: FaceMatchStatus.matched,
        similarity: similarity,
        message: 'Wajah cocok dengan foto profil ($percent%).',
      );
    }
    return FaceVerificationResult(
      status: FaceMatchStatus.mismatch,
      similarity: similarity,
      message:
          'Wajah tidak cocok dengan foto profil (kemiripan $percent%). '
          'Pastikan yang memotret adalah Anda sendiri, bukan orang lain.',
    );
  }

  Future<Interpreter?> _ensureInterpreter() async {
    if (_interpreter != null) return _interpreter;
    if (_modelAvailable == false) return null;
    try {
      final ByteData data = await rootBundle.load(modelAsset);
      final Uint8List bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final Interpreter interpreter = Interpreter.fromBuffer(bytes);
      _shape = _FaceModelShape.fromInterpreter(interpreter);
      _interpreter = interpreter;
      _modelAvailable = true;
      return interpreter;
    } catch (_) {
      // Model tidak ada / format tidak didukung: verifikasi dinonaktifkan.
      _modelAvailable = false;
      return null;
    }
  }

  Future<Uint8List?> _readFile(String path) async {
    try {
      return await File(path).readAsBytes();
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _downloadProfilePhoto(String photoKey) async {
    try {
      final String? url = await ProfilePhotoService.instance.urlFor(photoKey);
      if (url == null) return null;
      final http.Response response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      return response.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  Future<List<double>?> _embedding(
    Interpreter interpreter,
    Uint8List bytes,
  ) async {
    final _FaceModelShape shape =
        _shape ?? _FaceModelShape.fromInterpreter(interpreter);
    final img.Image? decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final img.Image oriented = img.bakeOrientation(decoded);

    final img.Image? face = await _cropLargestFace(oriented);
    if (face == null) return null;

    final img.Image resized = img.copyResize(
      face,
      width: shape.width,
      height: shape.height,
      interpolation: img.Interpolation.linear,
    );
    final Uint8List rgb = resized.getBytes(order: img.ChannelOrder.rgb);
    final Object input = shape.nchw
        ? _buildNchwInput(rgb, shape)
        : _buildNhwcInput(rgb, shape);
    final List<List<double>> output = List<List<double>>.generate(
      1,
      (_) => List<double>.filled(shape.outputLength, 0.0),
    );
    try {
      interpreter.run(input, output);
    } catch (_) {
      return null;
    }
    return _normalize(output.first);
  }

  /// ML Kit mendeteksi wajah pada salinan JPEG yang sudah di-rotate, sehingga
  /// koordinat bounding box cocok dengan `img.Image` yang di-crop.
  Future<img.Image?> _cropLargestFace(img.Image oriented) async {
    _detector ??= FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.accurate,
        enableLandmarks: false,
        enableContours: false,
        enableTracking: false,
      ),
    );

    Directory? directory;
    File? temp;
    try {
      directory = await Directory.systemTemp.createTemp('stars_face');
      temp = File('${directory.path}/face.jpg');
      await temp.writeAsBytes(img.encodeJpg(oriented, quality: 92));

      final List<Face> faces = await _detector!.processImage(
        InputImage.fromFilePath(temp.path),
      );
      if (faces.isEmpty) return null;

      Face best = faces.first;
      for (final Face face in faces) {
        final double area = face.boundingBox.width * face.boundingBox.height;
        final double bestArea =
            best.boundingBox.width * best.boundingBox.height;
        if (area > bestArea) best = face;
      }

      final box = best.boundingBox;
      final double padX = box.width * 0.22;
      final double padY = box.height * 0.22;
      final int left = math.max(0, (box.left - padX).round());
      final int top = math.max(0, (box.top - padY).round());
      final int right = math.min(oriented.width, (box.right + padX).round());
      final int bottom = math.min(oriented.height, (box.bottom + padY).round());
      if (right <= left || bottom <= top) return null;

      return img.copyCrop(
        oriented,
        x: left,
        y: top,
        width: right - left,
        height: bottom - top,
      );
    } catch (_) {
      return null;
    } finally {
      try {
        await temp?.delete();
        await directory?.delete(recursive: true);
      } catch (_) {
        // Temp file yang gagal dihapus tidak boleh menggagalkan absensi.
      }
    }
  }

  static Object _buildNhwcInput(Uint8List rgb, _FaceModelShape shape) {
    return List<List<List<List<double>>>>.generate(
      1,
      (_) => List<List<List<double>>>.generate(
        shape.height,
        (int y) => List<List<double>>.generate(shape.width, (int x) {
          final int index = (y * shape.width + x) * 3;
          return <double>[
            (rgb[index] - 127.5) / 128,
            (rgb[index + 1] - 127.5) / 128,
            (rgb[index + 2] - 127.5) / 128,
          ];
        }),
      ),
    );
  }

  static Object _buildNchwInput(Uint8List rgb, _FaceModelShape shape) {
    return List<List<List<List<double>>>>.generate(
      1,
      (_) => List<List<List<double>>>.generate(
        3,
        (int channel) => List<List<double>>.generate(
          shape.height,
          (int y) => List<double>.generate(shape.width, (int x) {
            final int index = (y * shape.width + x) * 3;
            return (rgb[index + channel] - 127.5) / 128;
          }),
        ),
      ),
    );
  }

  static List<double> _normalize(List<double> values) {
    double sum = 0;
    for (final double value in values) {
      sum += value * value;
    }
    if (sum <= 0) return values;
    final double norm = math.sqrt(sum);
    return values.map((double value) => value / norm).toList();
  }

  static double _cosine(List<double> a, List<double> b) {
    final int length = math.min(a.length, b.length);
    double dot = 0;
    for (int i = 0; i < length; i += 1) {
      dot += a[i] * b[i];
    }
    return dot;
  }
}

class _FaceModelShape {
  const _FaceModelShape({
    required this.height,
    required this.width,
    required this.nchw,
    required this.outputLength,
  });

  factory _FaceModelShape.fromInterpreter(Interpreter interpreter) {
    final List<int> input = interpreter.getInputTensor(0).shape;
    final List<int> output = interpreter.getOutputTensor(0).shape;
    final int outputLength = output.fold<int>(
      1,
      (int sum, int value) => sum * value,
    );
    if (input.length == 4) {
      if (input[3] == 3) {
        return _FaceModelShape(
          height: input[1],
          width: input[2],
          nchw: false,
          outputLength: outputLength,
        );
      }
      if (input[1] == 3) {
        return _FaceModelShape(
          height: input[2],
          width: input[3],
          nchw: true,
          outputLength: outputLength,
        );
      }
    }
    return _FaceModelShape(
      height: 112,
      width: 112,
      nchw: false,
      outputLength: outputLength,
    );
  }

  final int height;
  final int width;
  final bool nchw;
  final int outputLength;
}
