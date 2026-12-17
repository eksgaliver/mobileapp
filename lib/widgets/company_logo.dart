import 'package:material_ui/material_ui.dart';

import '../core/company_brand.dart';
import '../core/company_logo.dart';
import '../core/theme.dart';

/// Logo perusahaan dari bucket privat; jatuh ke monogram/inisial bila kosong.
class CompanyLogo extends StatelessWidget {
  const CompanyLogo({
    super.key,
    required this.brand,
    this.size = 30,
    this.radius = 9,
  });

  final CompanyBrand? brand;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final CompanyBrand? value = brand;
    return SizedBox(
      width: size,
      height: size,
      child: FutureBuilder<String?>(
        future: CompanyLogoService.instance.urlFor(value?.logo),
        builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
          final String? url = snapshot.data;
          if (url != null && url.isNotEmpty) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _fallback(value),
              ),
            );
          }
          return _fallback(value);
        },
      ),
    );
  }

  Widget _fallback(CompanyBrand? value) {
    final Color color = value?.primary ?? const Color(0xFF1D4ED8);
    final String name = value?.name.trim() ?? '';
    final String initials = name.isEmpty
        ? ''
        : name
              .split(RegExp(r'\s+'))
              .where((String part) => part.isNotEmpty)
              .take(2)
              .map((String part) => part[0].toUpperCase())
              .join();
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      alignment: Alignment.center,
      child: initials.isEmpty
          ? Icon(Icons.apartment_rounded, size: size * 0.5, color: color)
          : Text(
              initials,
              style: StarsText.title.copyWith(
                fontSize: size * 0.34,
                color: color,
              ),
            ),
    );
  }
}
