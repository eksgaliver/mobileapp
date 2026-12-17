import 'package:material_ui/material_ui.dart';

import '../core/app_role.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/company_brand.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/company_brand_bar.dart';
import '../widgets/workspace_switcher.dart';

/// Beranda pratinjau untuk super admin yang akunnya belum tertaut ke baris
/// karyawan. Workspace karyawan/supir butuh data karyawan (presensi, KPI, job
/// desk), jadi tab itu dikurangi menjadi halaman penjelasan + Profil.
class WorkspaceLinkNotice extends StatelessWidget {
  const WorkspaceLinkNotice({super.key, required this.role});

  final AppRole role;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 132),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: <Widget>[
          CompanyBrandBar(brand: CompanyBrandStore.instance.brand),
          const SizedBox(height: 14),
          Text(
            'WORKSPACE ${role.label.toUpperCase()}',
            style: StarsText.overline,
          ),
          const SizedBox(height: 6),
          Text('Pratinjau', style: StarsText.display.copyWith(fontSize: 28)),
          const SizedBox(height: 16),
          StarsCard(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
            child: Column(
              children: <Widget>[
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: StarsPalette.primary.withValues(alpha: 0.10),
                    border: Border.all(
                      color: StarsPalette.primary.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Icon(
                    roleIcon(role),
                    size: 26,
                    color: StarsPalette.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Akun belum tertaut ke data karyawan',
                  textAlign: TextAlign.center,
                  style: StarsText.headline.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 8),
                Text(
                  'Akun super admin ini tidak memiliki baris karyawan, jadi '
                  'presensi, KPI, dan job desk workspace ${role.label} belum '
                  'bisa dipakai. Semua data administrasi tetap tersedia di '
                  'workspace Super Admin.',
                  textAlign: TextAlign.center,
                  style: StarsText.body.copyWith(fontSize: 12.5, height: 1.6),
                ),
                const SizedBox(height: 18),
                ChromeButton(
                  label: 'Kembali ke Super Admin',
                  icon: Icons.admin_panel_settings_rounded,
                  onPressed: () => state.switchWorkspace(AppRole.superAdmin),
                  height: 46,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Butuh akses presensi? Minta HRD menautkan akun ini ke data '
            'karyawan, lalu login ulang.',
            style: StarsText.label.copyWith(
              fontSize: 10.5,
              height: 1.5,
              color: StarsPalette.inkFaint,
            ),
          ),
        ],
      ),
    );
  }
}
