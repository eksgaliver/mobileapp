import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../core/app_role.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'admin_complaints_screen.dart';
import 'admin_employees_screen.dart';
import 'approval_screen.dart';
import 'attendance_screen.dart';
import 'coming_soon_screen.dart';
import 'driver_history_screen.dart';
import 'driver_kpi_screen.dart';
import 'employees_directory_screen.dart';
import 'home_screen.dart';
import 'job_screen.dart';
import 'settings_screen.dart';
import 'superadmin_home_screen.dart';
import 'workspace_link_notice.dart';

/// Lets any tab jump to another tab (used by dashboard shortcuts).
class ShellController extends InheritedWidget {
  const ShellController({
    super.key,
    required this.goToTab,
    required this.goToLabel,
    required super.child,
  });

  final ValueChanged<int> goToTab;

  /// Lompat ke tab berdasarkan label (tab yang tidak ada diabaikan).
  final ValueChanged<String> goToLabel;

  static void goTo(BuildContext context, int index) {
    context.getInheritedWidgetOfExactType<ShellController>()?.goToTab(index);
  }

  static void goToNamed(BuildContext context, String label) {
    context.getInheritedWidgetOfExactType<ShellController>()?.goToLabel(label);
  }

  @override
  bool updateShouldNotify(ShellController oldWidget) => false;
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _ShellTab {
  const _ShellTab({
    required this.label,
    required this.icon,
    required this.page,
    this.center = false,
    this.hidden = false,
    this.swipeExcluded = false,
  });

  final String label;
  final IconData icon;
  final Widget page;
  final bool center;

  /// Tidak muncul di bottom navigation; hanya dicapai lewat geser.
  final bool hidden;

  /// Tetap bisa dibuka dari bottom navigation, tetapi dilewati saat geser.
  final bool swipeExcluded;
}

class _AppShellState extends State<AppShell> {
  final PageController _pageController = PageController();
  int _page = 0;
  double _dragDistance = 0;
  AppRole? _lastRole;

  /// Debounce agar deteksi ganda (gesture + pointer) tidak melompati dua tab.
  DateTime _lastSwipeAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Pointer mentah khusus Beranda ↔ Karyawan (halaman 0/1). Halaman itu tidak
  /// punya scroll horizontal, jadi sapuan tetap terbaca walau ListView vertikal
  /// memenangkan gesture arena.
  Offset? _pointerDown;
  Offset? _pointerLast;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppRole role = AppScope.of(context).role;
    if (role == _lastRole) return;
    final bool swapped = _lastRole != null;
    _lastRole = role;
    if (!swapped) return;
    _page = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pageController.hasClients) _pageController.jumpToPage(0);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<_ShellTab> _tabsFor(
    AppRole role,
    bool hasTeamMembers, {
    bool preview = false,
  }) {
    // Super admin tanpa baris karyawan: workspace karyawan/supir hanya
    // pratinjau karena presensi, KPI, dan job desk butuh data karyawan.
    if (preview) {
      return <_ShellTab>[
        _ShellTab(
          label: 'Beranda',
          icon: Icons.home_rounded,
          page: WorkspaceLinkNotice(role: role),
        ),
        const _ShellTab(
          label: 'Profil',
          icon: Icons.person_rounded,
          page: SettingsScreen(embedded: true),
        ),
      ];
    }
    return switch (role) {
      AppRole.karyawan => <_ShellTab>[
        const _ShellTab(
          label: 'Beranda',
          icon: Icons.home_rounded,
          page: HomeScreen(),
        ),
        if (hasTeamMembers)
          const _ShellTab(
            label: 'Karyawan',
            icon: Icons.groups_rounded,
            page: EmployeesDirectoryScreen(),
            hidden: true,
          ),
        // Halaman Job selalu ada; isinya ditentukan server dari divisi/jabatan.
        const _ShellTab(
          label: 'Job',
          icon: Icons.work_rounded,
          page: JobScreen(),
        ),
        const _ShellTab(
          label: 'Absensi',
          icon: Icons.fact_check_rounded,
          page: AttendanceScreen(),
          center: true,
          swipeExcluded: true,
        ),
        const _ShellTab(
          label: 'KPI',
          icon: Icons.insights_rounded,
          page: ComingSoonScreen(
            title: 'KPI',
            eyebrow: 'Penilaian kinerja',
            description:
                'KPI belum final. Target dan penilaian akan tampil di sini '
                'setelah modulnya dirilis HRD.',
          ),
        ),
        const _ShellTab(
          label: 'Profil',
          icon: Icons.person_rounded,
          page: SettingsScreen(embedded: true),
        ),
      ],
      AppRole.supir => <_ShellTab>[
        const _ShellTab(
          label: 'Beranda',
          icon: Icons.home_rounded,
          page: HomeScreen(),
        ),
        const _ShellTab(
          label: 'Histori',
          icon: Icons.history_rounded,
          page: DriverHistoryScreen(),
        ),
        const _ShellTab(
          label: 'KPI',
          icon: Icons.insights_rounded,
          page: DriverKpiScreen(),
        ),
        const _ShellTab(
          label: 'Profil',
          icon: Icons.person_rounded,
          page: SettingsScreen(embedded: true),
        ),
      ],
      // Super admin: pusat data tanpa presensi. Absensi, KPI, dan job desk
      // sengaja tidak ada; peran itu bisa dipakai lewat "Ganti workspace".
      AppRole.superAdmin => <_ShellTab>[
        const _ShellTab(
          label: 'Beranda',
          icon: Icons.home_rounded,
          page: SuperAdminHomeScreen(),
        ),
        const _ShellTab(
          label: 'Karyawan',
          icon: Icons.groups_rounded,
          page: AdminEmployeesScreen(),
        ),
        const _ShellTab(
          label: 'Approval',
          icon: Icons.task_alt_rounded,
          page: ApprovalScreen(role: 'super_admin', embedded: true),
        ),
        const _ShellTab(
          label: 'Aduan',
          icon: Icons.forum_rounded,
          page: AdminComplaintsScreen(),
        ),
        const _ShellTab(
          label: 'Profil',
          icon: Icons.person_rounded,
          page: SettingsScreen(embedded: true),
        ),
      ],
    };
  }

  /// Pindah tab lewat bottom navigation / pintasan (indeks tab yang terlihat).
  void _goToVisible(int visibleIndex, List<_ShellTab> tabs) {
    final List<int> pages = <int>[
      for (int i = 0; i < tabs.length; i += 1)
        if (!tabs[i].hidden) i,
    ];
    if (visibleIndex < 0 || visibleIndex >= pages.length) return;
    _animateToPage(pages[visibleIndex]);
  }

  void _animateToPage(int page) {
    if (page == _page) return;
    if (!_pageController.hasClients) {
      setState(() => _page = page);
      return;
    }
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  /// Geser satu halaman, melompati tab yang dikecualikan (Absensi / SPB).
  /// Halaman tersembunyi hanya bisa dimasuki dari Beranda ke kiri.
  void _swipe(int direction, List<_ShellTab> tabs) {
    final DateTime now = DateTime.now();
    if (now.difference(_lastSwipeAt) < const Duration(milliseconds: 420)) {
      return;
    }
    _lastSwipeAt = now;

    // Swipe kanan dari halaman Karyawan (hidden) kembali ke Beranda.
    if (direction < 0 && _page == 1 && tabs[1].hidden) {
      _animateToPage(0);
      return;
    }

    final bool fromHomeToHidden = _page == 0 && direction == 1;
    int next = _page + direction;
    while (next >= 0 &&
        next < tabs.length &&
        (tabs[next].swipeExcluded ||
            (tabs[next].hidden && !fromHomeToHidden))) {
      next += direction;
    }
    if (next < 0 || next >= tabs.length) return;
    _animateToPage(next);
  }

  void _trackPointerDown(PointerDownEvent event) {
    if (_page > 1) {
      _pointerDown = null;
      _pointerLast = null;
      return;
    }
    _pointerDown = event.position;
    _pointerLast = event.position;
  }

  void _trackPointerMove(PointerMoveEvent event) {
    if (_pointerDown == null) return;
    _pointerLast = event.position;
  }

  void _trackPointerUp(PointerUpEvent event, List<_ShellTab> tabs) {
    final Offset? start = _pointerDown;
    final Offset? last = _pointerLast;
    _pointerDown = null;
    _pointerLast = null;
    if (start == null || last == null) return;

    final Offset delta = last - start;
    if (delta.dx.abs() < 48) return;
    if (delta.dx.abs() < delta.dy.abs() * 1.2) return;
    _swipe(delta.dx < 0 ? 1 : -1, tabs);
  }

  /// Indeks bottom navigation yang disorot; halaman tersembunyi memakai tab
  /// terlihat sebelumnya (Beranda).
  int _selectedVisible(List<_ShellTab> tabs) {
    final List<int> pages = <int>[
      for (int i = 0; i < tabs.length; i += 1)
        if (!tabs[i].hidden) i,
    ];
    int chosen = 0;
    for (int i = 0; i < pages.length; i += 1) {
      if (pages[i] <= _page) {
        chosen = i;
      } else {
        break;
      }
    }
    return chosen;
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppRole role = state.role;
    final bool preview =
        state.canSwitchWorkspace &&
        !state.hasEmployeeLink &&
        (role == AppRole.karyawan || role == AppRole.supir);
    final List<_ShellTab> tabs = _tabsFor(
      role,
      state.hasTeamMembers,
      preview: preview,
    );
    final List<_ShellTab> visibleTabs = tabs
        .where((_ShellTab tab) => !tab.hidden)
        .toList();
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      extendBody: true,
      body: ShellController(
        goToTab: (int index) => _goToVisible(index, tabs),
        goToLabel: (String label) {
          final int index = visibleTabs.indexWhere(
            (_ShellTab tab) => tab.label == label,
          );
          if (index >= 0) _goToVisible(index, tabs);
        },
        child: StarsBackground(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) => _dragDistance = 0,
            onHorizontalDragUpdate: (DragUpdateDetails details) {
              _dragDistance += details.primaryDelta ?? 0;
            },
            onHorizontalDragEnd: (DragEndDetails details) {
              final double velocity = details.primaryVelocity ?? 0;
              final bool fling = velocity.abs() >= 180;
              final bool drag = _dragDistance.abs() >= 48;
              if (!fling && !drag) return;
              final double direction = fling ? velocity : _dragDistance;
              _swipe(direction < 0 ? 1 : -1, tabs);
            },
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: _trackPointerDown,
              onPointerMove: _trackPointerMove,
              onPointerCancel: (_) {
                _pointerDown = null;
                _pointerLast = null;
              },
              onPointerUp: (PointerUpEvent event) =>
                  _trackPointerUp(event, tabs),
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (int page) => setState(() => _page = page),
                itemCount: tabs.length,
                itemBuilder: (BuildContext context, int index) =>
                    tabs[index].page,
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: _NavBar(
          index: _selectedVisible(tabs),
          tabs: visibleTabs,
          onChanged: (int index) => _goToVisible(index, tabs),
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({
    required this.index,
    required this.tabs,
    required this.onChanged,
  });

  final int index;
  final List<_ShellTab> tabs;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final int centerIndex = tabs.indexWhere((_ShellTab tab) => tab.center);
    return SizedBox(
      height: centerIndex >= 0 ? 88 : 78,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF1B2A4A).withValues(alpha: 0.14),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: StarsPalette.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        for (int i = 0; i < tabs.length; i++)
                          Expanded(
                            child: i == centerIndex
                                ? const SizedBox.shrink()
                                : _NavItem(
                                    label: tabs[i].label,
                                    icon: tabs[i].icon,
                                    active: index == i,
                                    onTap: () => onChanged(i),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (centerIndex >= 0)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: _CenterNavButton(
                  label: tabs[centerIndex].label,
                  icon: tabs[centerIndex].icon,
                  active: index == centerIndex,
                  onTap: () => onChanged(centerIndex),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CenterNavButton extends StatelessWidget {
  const _CenterNavButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: 'Tab $label',
      child: SizedBox(
        width: 74,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(28),
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: StarsPalette.origami,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: StarsPalette.primary.withValues(
                            alpha: active ? 0.38 : 0.24,
                          ),
                          blurRadius: active ? 24 : 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Icon(icon, size: 23, color: Colors.white),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    style: StarsText.label.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: active
                          ? StarsPalette.primary
                          : StarsPalette.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: 'Tab $label',
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: active
                ? StarsPalette.primary.withValues(alpha: 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    icon,
                    size: 20,
                    color: active
                        ? StarsPalette.primary
                        : StarsPalette.inkFaint,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: 0.2,
                      color: active
                          ? StarsPalette.primary
                          : StarsPalette.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
