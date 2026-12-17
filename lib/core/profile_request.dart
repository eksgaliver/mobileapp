import 'api_client.dart';
import 'auth_service.dart';
import 'image_upload.dart';

/// Profil yang boleh diedit sendiri lewat aplikasi.
class MyProfile {
  const MyProfile({
    required this.id,
    required this.code,
    required this.fullName,
    required this.nickname,
    required this.phone,
    required this.email,
    required this.address,
    required this.photo,
  });

  factory MyProfile.fromJson(Map<String, dynamic> data) {
    return MyProfile(
      id: data['id']?.toString() ?? '',
      code: data['employeeCode']?.toString() ?? '',
      fullName: data['fullName']?.toString() ?? '',
      nickname: data['nickname']?.toString(),
      phone: data['phone']?.toString(),
      email: data['email']?.toString(),
      address: data['address']?.toString(),
      photo: data['photo']?.toString(),
    );
  }

  final String id;
  final String code;
  final String fullName;
  final String? nickname;
  final String? phone;
  final String? email;
  final String? address;
  final String? photo;
}

/// Pengajuan perubahan profil (terbaru) milik karyawan ini.
class ProfileChange {
  const ProfileChange({
    required this.id,
    required this.status,
    required this.payload,
    required this.photo,
    required this.note,
    required this.requestedAt,
    required this.decidedAt,
    required this.decisionNote,
  });

  factory ProfileChange.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic> payload = data['payload'] is Map
        ? Map<String, dynamic>.from(data['payload'] as Map)
        : const <String, dynamic>{};
    DateTime? parse(Object? value) {
      final String text = value?.toString() ?? '';
      return text.isEmpty ? null : DateTime.tryParse(text)?.toLocal();
    }

    return ProfileChange(
      id: data['id']?.toString() ?? '',
      status: data['status']?.toString() ?? 'pending',
      payload: payload,
      photo: data['photo']?.toString(),
      note: data['note']?.toString(),
      requestedAt: parse(data['requestedAt']),
      decidedAt: parse(data['decidedAt']),
      decisionNote: data['decisionNote']?.toString(),
    );
  }

  final String id;
  final String status;
  final Map<String, dynamic> payload;
  final String? photo;
  final String? note;
  final DateTime? requestedAt;
  final DateTime? decidedAt;
  final String? decisionNote;

  bool get isPending => status == 'pending';
}

class MyProfileBundle {
  const MyProfileBundle({required this.profile, required this.latest});
  final MyProfile profile;
  final ProfileChange? latest;
}

Future<String> _requireToken() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  return token;
}

/// Profil sendiri + status pengajuan terakhir.
Future<MyProfileBundle> fetchMyProfile() async {
  final String token = await _requireToken();
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/people/employees/me/profile',
    token: token,
  );
  final Map<String, dynamic> profile = data['profile'] is Map
      ? Map<String, dynamic>.from(data['profile'] as Map)
      : const <String, dynamic>{};
  final Map<String, dynamic>? pending = data['pending'] is Map
      ? Map<String, dynamic>.from(data['pending'] as Map)
      : null;
  if (profile.isEmpty) {
    throw const ApiException('Profil tidak ditemukan untuk akun ini.');
  }
  return MyProfileBundle(
    profile: MyProfile.fromJson(profile),
    latest: pending == null ? null : ProfileChange.fromJson(pending),
  );
}

/// Kirim pengajuan edit profil + foto. Data baru berlaku setelah HRD setuju.
Future<ProfileChange> submitProfileChange({
  required String? nickname,
  required String? phone,
  required String? address,
  String? note,
  String? photoPath,
}) async {
  final String token = await _requireToken();
  final Map<String, String> fields = <String, String>{};
  void add(String key, String? value) {
    final String text = value?.trim() ?? '';
    if (text.isNotEmpty) fields[key] = text;
  }

  add('nickname', nickname);
  add('phone', phone);
  add('address', address);
  add('note', note);

  final bool hasPhoto = photoPath != null && photoPath.isNotEmpty;
  final String? uploadPhoto = hasPhoto
      ? await prepareImageForUpload(photoPath, maxSide: 1400, quality: 80)
      : null;
  final Map<String, String> files = !hasPhoto
      ? const <String, String>{}
      : <String, String>{'photo': uploadPhoto!};

  try {
    final Map<String, dynamic> data = await ApiClient.instance.postMultipart(
      '/people/employees/me/profile-request',
      fields: fields,
      files: files,
      token: token,
    );
    final Map<String, dynamic> request = data['request'] is Map
        ? Map<String, dynamic>.from(data['request'] as Map)
        : const <String, dynamic>{};
    return ProfileChange.fromJson(request);
  } finally {
    if (hasPhoto) await discardPreparedImage(photoPath, uploadPhoto!);
  }
}

/// Pesan ramah untuk kode error API yang mungkin muncul di layar profil.
String profileErrorText(Object error) {
  if (error is ApiException) {
    switch (error.payload['error']?.toString()) {
      case 'profile_request_pending':
        return 'Masih ada pengajuan profil yang menunggu keputusan HRD.';
      case 'nothing_to_change':
        return 'Belum ada data yang berubah. Ubah minimal satu isian atau pilih foto baru.';
      case 'photo_too_large':
        return 'Ukuran foto melebihi 5 MB. Pilih foto yang lebih kecil.';
      case 'photo_type_invalid':
        return 'Foto harus berupa JPG, PNG, atau WEBP.';
      case 'storage_not_configured':
        return 'Penyimpanan foto belum aktif di server. Hubungi admin.';
    }
    return error.message;
  }
  return 'Pengajuan gagal dikirim: $error';
}
