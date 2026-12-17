import 'package:material_ui/material_ui.dart';

import '../core/app_role.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import 'chrome.dart';

/// Pilihan workspace akun super admin. Satu akun tetap dipakai (token tidak
/// berubah): super admin hanya berpindah tampilan ke karyawan, supir, atau
/// kembali ke administrasi.
const List<AppRole> switchableRoles = <AppRole>[
  AppRole.karyawan,
  AppRole.supir,
  AppRole.superAdmin,
];

IconData roleIcon(AppRole role) => switch (role) {
  AppRole.karyawan => Icons.badge_rounded,
  AppRole.supir => Icons.local_shipping_rounded,
  AppRole.superAdmin => Icons.admin_panel_settings_rounded,
};

/// Kartu "Ganti workspace" untuk menu Profil. Hanya dirender bila akun
/// berperan super admin; peran lain tidak melihat pilihan ini.
class WorkspaceSwitcherCard extends StatelessWidget {
  const WorkspaceSwitcherCard({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    if (!state.canSwitchWorkspace) return const SizedBox.shrink();
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < switchableRoles.length; i += 1) ...<Widget>[
            if (i > 0) const Hairline(),
            _WorkspaceRow(
              role: switchableRoles[i],
              active: state.role == switchableRoles[i],
              onTap: () async {
                if (state.role == switchableRoles[i]) return;
                final AppRole next = switchableRoles[i];
                await state.switchWorkspace(next);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('Workspace ${next.label} aktif.')),
                  );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _WorkspaceRow extends StatelessWidget {
  const _WorkspaceRow({
    required this.role,
    required this.active,
    required this.onTap,
  });

  final AppRole role;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: active
                    ? StarsPalette.primary.withValues(alpha: 0.10)
                    : StarsPalette.surfaceSunken,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: active
                      ? StarsPalette.primary.withValues(alpha: 0.35)
                      : StarsPalette.border,
                ),
              ),
              child: Icon(
                roleIcon(role),
                size: 16,
                color: active ? StarsPalette.primary : StarsPalette.inkMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    role.label,
                    style: StarsText.title.copyWith(
                      fontSize: 13.5,
                      color: active ? StarsPalette.primary : StarsPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    role.description,
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (active)
              const Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: StarsPalette.primary,
              )
            else
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: StarsPalette.inkFaint,
              ),
          ],
        ),
      ),
    );
  }
}
