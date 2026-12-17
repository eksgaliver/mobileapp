import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Identitas tenant + palet merek dari `companies`.
class CompanyBrand {
  const CompanyBrand({
    required this.name,
    this.legalName,
    this.code,
    this.logo,
    this.primaryHex = '#1D4ED8',
    this.secondaryHex = '#0F766E',
  });

  factory CompanyBrand.fromJson(Map<String, dynamic> data) {
    return CompanyBrand(
      name: data['name']?.toString().trim() ?? '',
      legalName: data['legalName']?.toString().trim(),
      code: data['code']?.toString(),
      logo: data['logo']?.toString(),
      primaryHex: data['primaryColor']?.toString() ?? '#1D4ED8',
      secondaryHex: data['secondaryColor']?.toString() ?? '#0F766E',
    );
  }

  final String name;
  final String? legalName;
  final String? code;

  /// App path (`/master/companies/logo/...`) atau URL langsung.
  final String? logo;
  final String primaryHex;
  final String secondaryHex;

  Color get primary => brandColor(primaryHex);
  Color get secondary =>
      brandColor(secondaryHex, fallback: const Color(0xFF0F766E));

  /// Nama perusahaan resmi; fallback ke nama pendek tenant.
  String get displayName {
    final String legal = legalName?.trim() ?? '';
    return legal.isNotEmpty ? legal : name;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'legalName': legalName,
    'code': code,
    'logo': logo,
    'primaryColor': primaryHex,
    'secondaryColor': secondaryHex,
  };
}

/// `#RRGGBB`/`#AARRGGBB` → Color; nilai rusak memakai [fallback].
Color brandColor(String? value, {Color fallback = const Color(0xFF1D4ED8)}) {
  final String text = (value ?? '').trim().replaceFirst('#', '');
  if (text.length != 6 && text.length != 8) return fallback;
  final int? parsed = int.tryParse(text, radix: 16);
  if (parsed == null) return fallback;
  return Color(text.length == 8 ? parsed : 0xFF000000 | parsed);
}

/// Menyimpan identitas tenant terakhir supaya logo tetap tampil saat offline
/// dan saat layar Profil dibuka sebelum beranda selesai memuat.
final class CompanyBrandStore extends ChangeNotifier {
  CompanyBrandStore._();

  static final CompanyBrandStore instance = CompanyBrandStore._();

  static const String _key = 'stars_company_brand';

  CompanyBrand? _brand;

  CompanyBrand? get brand => _brand;

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      _brand = CompanyBrand.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      // Cache merek opsional.
    }
  }

  Future<void> save(CompanyBrand? brand) async {
    if (brand == null || brand.name.isEmpty) return;
    if (jsonEncode(_brand?.toJson()) == jsonEncode(brand.toJson())) return;
    _brand = brand;
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(brand.toJson()));
    } catch (_) {
      // Tetap berlaku untuk sesi ini.
    }
  }
}
