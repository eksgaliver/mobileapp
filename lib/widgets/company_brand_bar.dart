import 'package:material_ui/material_ui.dart';

import '../core/company_brand.dart';
import '../core/theme.dart';
import 'company_logo.dart';

/// Baris identitas tenant di beranda: logo, nama perusahaan, aksen sekunder.
class CompanyBrandBar extends StatelessWidget {
  const CompanyBrandBar({super.key, required this.brand});

  final CompanyBrand? brand;

  @override
  Widget build(BuildContext context) {
    final CompanyBrand? value = brand;
    final Color secondary = value?.secondary ?? const Color(0xFF0F766E);
    final String title = value?.displayName.isNotEmpty == true
        ? value!.displayName
        : 'Perusahaan';
    final String? code = value?.code?.trim();
    return Row(
      children: <Widget>[
        CompanyLogo(brand: value, size: 30, radius: 9),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StarsText.title.copyWith(fontSize: 12.5),
              ),
              if (code != null && code.isNotEmpty) ...<Widget>[
                const SizedBox(height: 1),
                Text(
                  code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.mono.copyWith(
                    fontSize: 9.5,
                    color: StarsPalette.inkFaint,
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: secondary, shape: BoxShape.circle),
        ),
      ],
    );
  }
}
