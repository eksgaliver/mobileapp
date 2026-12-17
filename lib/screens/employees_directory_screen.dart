import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/connectivity_service.dart';
import '../core/profile_photo.dart';
import '../core/team.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

class _DirectoryPerson {
  const _DirectoryPerson({
    required this.id,
    required this.code,
    required this.name,
    required this.position,
    required this.joinDate,
    required this.photo,
    required this.type,
    required this.status,
    this.phone,
    this.email,
    this.department,
    this.approverName,
  });

  factory _DirectoryPerson.fromTeam(TeamMember member) {
    return _DirectoryPerson(
      id: member.id,
      code: member.code ?? '',
      name: member.name,
      position: member.position,
      joinDate: DateTime.tryParse(member.joinDate ?? ''),
      photo: member.photo,
      type: member.type ?? '',
      status: 'active',
      phone: member.phone,
      email: member.email,
      department: member.department,
      approverName: member.approverName ?? member.managerName,
    );
  }

  final String id;
  final String code;
  final String name;
  final String? position;
  final DateTime? joinDate;
  final String? photo;
  final String type;
  final String status;
  final String? phone;
  final String? email;
  final String? department;
  final String? approverName;

  bool get isDriver => type == 'D';
}

extension on _DirectoryPerson {
  String get initialsLabel {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  String get tenureLabel {
    final DateTime? start = joinDate;
    if (start == null) return '';
    final DateTime now = DateTime.now();
    int months = (now.year - start.year) * 12 + now.month - start.month;
    if (now.day < start.day) months -= 1;
    if (months <= 0) return 'Baru bergabung';
    final int years = months ~/ 12;
    final int rest = months % 12;
    if (years == 0) return '$rest bln';
    if (rest == 0) return '$years thn';
    return '$years thn $rest bln';
  }
}

/// Halaman tersembunyi di sisi Beranda: direktori karyawan dalam bentuk kartu
/// foto, mirip halaman `/karyawan` di web. Dibuka dengan menggeser ke kiri.
class EmployeesDirectoryScreen extends StatefulWidget {
  const EmployeesDirectoryScreen({super.key, this.showBack = false});

  /// true bila dibuka sebagai halaman (tombol kembali + Scaffold sendiri),
  /// false saat dipakai sebagai halaman geser Beranda.
  final bool showBack;

  @override
  State<EmployeesDirectoryScreen> createState() =>
      _EmployeesDirectoryScreenState();
}

class _EmployeesDirectoryScreenState extends State<EmployeesDirectoryScreen>
    with ConnectionRecovery<EmployeesDirectoryScreen> {
  List<_DirectoryPerson>? _people;
  TeamOverview _team = TeamOverview.empty;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: direktori karyawan dimuat ulang otomatis.
  @override
  void onConnectionRestored() {
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      // Halaman Anggota hanya berisi karyawan yang menjadi tanggung jawab
      // akun ini: seluruh staf departemen untuk kepala departemen, atau
      // bawahan langsung untuk atasan lain.
      final TeamOverview team = await fetchTeam();
      final List<_DirectoryPerson> rows =
          team.members
              .map(_DirectoryPerson.fromTeam)
              .where(
                (_DirectoryPerson person) =>
                    person.name.isNotEmpty && person.status == 'active',
              )
              .toList()
            ..sort((_DirectoryPerson a, _DirectoryPerson b) {
              final int byPosition = (a.position ?? '').compareTo(
                b.position ?? '',
              );
              return byPosition != 0 ? byPosition : a.name.compareTo(b.name);
            });
      if (!mounted) return;
      setState(() {
        _team = team;
        _people = rows;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _people = const <_DirectoryPerson>[];
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _people = const <_DirectoryPerson>[];
        _error = 'Direktori tidak dapat dimuat: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String query = _query.trim().toLowerCase();
    final List<_DirectoryPerson> rows = (_people ?? const <_DirectoryPerson>[])
        .where(
          (_DirectoryPerson person) =>
              query.isEmpty ||
              person.name.toLowerCase().contains(query) ||
              (person.position ?? '').toLowerCase().contains(query) ||
              person.code.toLowerCase().contains(query),
        )
        .toList();

    final Widget content = SafeArea(
      bottom: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      if (widget.showBack) ...<Widget>[
                        GhostIconButton(
                          icon: Icons.arrow_back_rounded,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _team.isDepartmentScope
                                  ? 'ANGGOTA DEPARTEMEN'
                                  : 'KARYAWAN',
                              style: StarsText.overline,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _team.isDepartmentScope
                                  ? (_team.department ?? 'Anggota')
                                  : 'Direktori tim',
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
                      StatusBadge(
                        label: '${rows.length} orang',
                        color: StarsPalette.primary,
                        dense: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (!widget.showBack)
                    Row(
                      children: <Widget>[
                        const Icon(Icons.swipe_right_rounded, size: 13),
                        const SizedBox(width: 5),
                        Text(
                          'Geser ke kanan untuk kembali ke Beranda.',
                          style: StarsText.label.copyWith(
                            fontSize: 10.5,
                            color: StarsPalette.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (String value) => setState(() => _query = value),
                    style: StarsText.body.copyWith(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'Cari nama, jabatan, atau ID karyawan…',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                    ),
                  ),
                  if (_team.isDepartmentScope && _error == null) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: StarsPalette.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(
                            Icons.verified_user_rounded,
                            size: 18,
                            color: StarsPalette.primary,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Daftar ini berisi seluruh anggota aktif '
                              '${_team.department ?? 'departemen'}. Approval '
                              'pengajuan mereka mengikuti atasan atau kepala '
                              'departemen.',
                              style: StarsText.body.copyWith(
                                fontSize: 11,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: StarsText.body.copyWith(
                        fontSize: 12,
                        color: StarsPalette.absent,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
          if (_people == null)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (rows.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: Text(
                  query.isEmpty
                      ? (_team.isDepartmentScope
                            ? 'Belum ada anggota departemen.'
                            : 'Belum ada karyawan aktif.')
                      : 'Tidak ada karyawan yang cocok.',
                  style: StarsText.body.copyWith(fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 140),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 3 / 4,
                ),
                delegate: SliverChildBuilderDelegate(
                  (BuildContext context, int index) => _PersonCard(
                    person: rows[index],
                    onTap: () => _showDetail(rows[index]),
                  ),
                  childCount: rows.length,
                ),
              ),
            ),
        ],
      ),
    );

    if (!widget.showBack) return content;
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(child: content),
    );
  }

  Future<void> _showDetail(_DirectoryPerson person) async {
    await showModalBottomSheet<void>(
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
                _Avatar(person: person, size: 58),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        person.name,
                        style: StarsText.headline.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        person.position ??
                            (person.isDriver ? 'Supir' : 'Karyawan'),
                        style: StarsText.body.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Hairline(),
            const SizedBox(height: 10),
            _Detail(
              label: 'ID karyawan',
              value: person.code.isEmpty ? '—' : person.code,
            ),
            if ((person.department ?? '').isNotEmpty)
              _Detail(label: 'Departemen', value: person.department!),
            if ((person.approverName ?? '').isNotEmpty)
              _Detail(label: 'Atasan approval', value: person.approverName!),
            _Detail(
              label: 'Masa kerja',
              value: person.tenureLabel.isEmpty ? '—' : person.tenureLabel,
            ),
            _Detail(
              label: 'Bergabung',
              value: person.joinDate == null
                  ? '—'
                  : '${person.joinDate!.day.toString().padLeft(2, '0')}/'
                        '${person.joinDate!.month.toString().padLeft(2, '0')}/'
                        '${person.joinDate!.year}',
            ),
            _Detail(
              label: 'Tipe',
              value: person.isDriver ? 'Supir' : 'Karyawan',
            ),
            if ((person.phone ?? '').isNotEmpty)
              _Detail(label: 'Telepon', value: person.phone!),
            if ((person.email ?? '').isNotEmpty)
              _Detail(label: 'Email', value: person.email!),
          ],
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.person, required this.onTap});

  final _DirectoryPerson person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _Avatar(person: person, size: double.infinity, rounded: false),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Colors.transparent, Color(0xCC101828)],
                    stops: <double>[0.45, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    person.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.title.copyWith(
                      fontSize: 12.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    person.position ?? (person.isDriver ? 'Supir' : 'Karyawan'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.label.copyWith(
                      fontSize: 9.5,
                      color: Colors.white70,
                    ),
                  ),
                  if (person.tenureLabel.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 3),
                    Text(
                      person.tenureLabel,
                      style: StarsText.label.copyWith(
                        fontSize: 9,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatefulWidget {
  const _Avatar({
    required this.person,
    required this.size,
    this.rounded = true,
  });

  final _DirectoryPerson person;
  final double size;
  final bool rounded;

  @override
  State<_Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<_Avatar> {
  String? _url;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _Avatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.person.photo != widget.person.photo) _resolve();
  }

  /// Foto privat: minta presigned URL ke API, bukan menempelkan Bearer pada
  /// URL S3 (S3 menolak dua mekanisme auth sekaligus).
  Future<void> _resolve() async {
    final String? key = widget.person.photo;
    if (key == null || key.trim().isEmpty) {
      if (mounted) setState(() => _url = null);
      return;
    }
    final String? url = await ProfilePhotoService.instance.urlFor(key);
    if (!mounted || widget.person.photo != key) return;
    setState(() => _url = url);
  }

  @override
  Widget build(BuildContext context) {
    final String? url = _url;
    final double size = widget.size;
    final Widget fallback = Container(
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF0EDFF)],
        ),
      ),
      child: Text(
        widget.person.initialsLabel,
        style: StarsText.title.copyWith(
          fontSize: size.isFinite ? size * 0.3 : 28,
          color: StarsPalette.primary,
        ),
      ),
    );
    return SizedBox(
      width: size.isFinite ? size : null,
      height: size.isFinite ? size : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          widget.rounded ? (size.isFinite ? size / 2 : 16) : 0,
        ),
        child: url == null
            ? fallback
            : Image.network(
                url,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 100,
            child: Text(label, style: StarsText.label.copyWith(fontSize: 11)),
          ),
          Expanded(
            child: Text(value, style: StarsText.title.copyWith(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
