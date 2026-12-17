import 'package:material_ui/material_ui.dart';

import '../core/connectivity_service.dart';
import '../core/team.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/profile_avatar.dart';

/// Menu "Tim saya": avatar bawahan langsung, detail saat diketuk.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen>
    with ConnectionRecovery<TeamScreen> {
  TeamOverview _team = TeamOverview.empty;
  String? _error;
  bool _loading = true;

  List<TeamMember> get _members => _team.members;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: daftar tim dimuat ulang otomatis.
  @override
  void onConnectionRestored() {
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final TeamOverview team = await fetchTeam();
      if (!mounted) return;
      setState(() {
        _team = team;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Tim tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  String _typeLabel(String? type) => switch (type) {
    'D' => 'Supir',
    'MK' => 'Mekanik',
    'K' => 'Karyawan',
    'M' => 'Manajer',
    _ => 'Staff',
  };

  static String _date(String? value) {
    if (value == null || value.isEmpty) return '—';
    final DateTime? parsed = DateTime.tryParse(value)?.toLocal();
    if (parsed == null) return value;
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year}';
  }

  Future<void> _showDetail(TeamMember member) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => Container(
        decoration: const BoxDecoration(
          color: StarsPalette.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.fromBorderSide(
            BorderSide(color: StarsPalette.borderStrong),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          22 + MediaQuery.paddingOf(sheetContext).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: StarsPalette.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                ProfileAvatar(
                  initials: member.initials,
                  photoKey: member.photo,
                  size: 52,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        member.name,
                        style: StarsText.headline.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        member.position?.trim().isNotEmpty == true
                            ? member.position!
                            : _typeLabel(member.type),
                        style: StarsText.body.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                if (member.code != null)
                  StatusBadge(
                    label: member.code!,
                    color: StarsPalette.chromeMid,
                    dense: true,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _DetailRow(label: 'Departemen', value: member.department),
            const Hairline(),
            _DetailRow(label: 'Wilayah', value: member.region),
            const Hairline(),
            _DetailRow(label: 'Tipe', value: _typeLabel(member.type)),
            const Hairline(),
            _DetailRow(
              label: 'Atasan approval',
              value: member.approverName ?? member.managerName,
            ),
            const Hairline(),
            _DetailRow(label: 'Bergabung', value: _date(member.joinDate)),
            const Hairline(),
            _DetailRow(label: 'Telepon', value: member.phone),
            const Hairline(),
            _DetailRow(label: 'Email', value: member.email),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    GhostIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _team.isDepartmentScope
                                ? 'ANGGOTA DEPARTEMEN'
                                : 'TIM SAYA',
                            style: StarsText.overline,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _team.isDepartmentScope
                                ? (_team.department ?? 'Anggota')
                                : 'Bawahan langsung',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StarsText.display.copyWith(fontSize: 24),
                          ),
                          if (_team.isDepartmentScope) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              'Kepala: ${_team.headName ?? '—'} · semua '
                              'anggota aktif',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StarsText.label.copyWith(
                                fontSize: 10.5,
                                color: StarsPalette.inkMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_members.isNotEmpty)
                      StatusBadge(
                        label: '${_members.length} orang',
                        color: StarsPalette.primary,
                        dense: true,
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                if (!_loading &&
                    _error == null &&
                    _team.isDepartmentScope) ...<Widget>[
                  StarsCard(
                    radius: 16,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.verified_user_rounded,
                          size: 20,
                          color: StarsPalette.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Semua karyawan aktif di '
                            '${_team.department ?? 'departemen ini'} tampil '
                            'di sini. Approval mengikuti atasan langsung, '
                            'atau kepala departemen bila atasan belum diisi.',
                            style: StarsText.body.copyWith(
                              fontSize: 11.5,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Tidak dapat dimuat',
                          style: StarsText.title.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _error!,
                          style: StarsText.body.copyWith(
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  )
                else if (_members.isEmpty)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.groups_rounded,
                          size: 22,
                          color: StarsPalette.inkMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _team.isDepartmentScope
                              ? 'Belum ada anggota departemen'
                              : 'Belum ada bawahan langsung',
                          style: StarsText.title.copyWith(fontSize: 14),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _team.isDepartmentScope
                              ? 'Tambahkan karyawan ke departemen ini lewat '
                                    'dashboard HRD. Setelah ada anggota, '
                                    'halaman ini terisi otomatis.'
                              : 'Menu ini terisi otomatis ketika HRD menetapkan '
                                    'Anda sebagai atasan (owned by) karyawan lain.',
                          style: StarsText.body.copyWith(
                            fontSize: 12,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ..._members.map(
                    (TeamMember member) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _showDetail(member),
                        child: StarsCard(
                          radius: 16,
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          child: Row(
                            children: <Widget>[
                              ProfileAvatar(
                                initials: member.initials,
                                photoKey: member.photo,
                                size: 42,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      member.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: StarsText.title.copyWith(
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      member.position?.trim().isNotEmpty == true
                                          ? member.position!
                                          : _typeLabel(member.type),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: StarsText.label.copyWith(
                                        fontSize: 10,
                                        color: StarsPalette.inkFaint,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: StarsPalette.inkFaint,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value?.trim().isNotEmpty == true ? value! : '—',
              style: StarsText.title.copyWith(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
