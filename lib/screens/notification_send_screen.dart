import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/auth_service.dart';
import '../core/notification_admin.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Cerminan halaman web `/notifikasi-send`: kirim pengumuman ke semua karyawan
/// aktif atau daftar terpilih. Baris masuk notification line; perangkat lain
/// menampilkannya sebagai notifikasi lokal tanpa dering.
class NotificationSendScreen extends StatefulWidget {
  const NotificationSendScreen({super.key});

  @override
  State<NotificationSendScreen> createState() => _NotificationSendScreenState();
}

class _PickEmployee {
  const _PickEmployee({
    required this.id,
    required this.code,
    required this.name,
  });

  factory _PickEmployee.fromJson(Map<String, dynamic> data) {
    return _PickEmployee(
      id: data['id']?.toString() ?? '',
      code: data['employeeCode']?.toString() ?? '',
      name: data['fullName']?.toString() ?? '',
    );
  }

  final String id;
  final String code;
  final String name;
}

class _NotificationSendScreenState extends State<NotificationSendScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  final TextEditingController _search = TextEditingController();

  bool _everyone = true;
  int _ttlSeconds = 21600;
  final Set<String> _selected = <String>{};

  List<_PickEmployee>? _employees;
  List<BroadcastLogRow>? _history;
  String _role = '';
  bool _roleLoaded = false;
  bool _sending = false;
  String? _error;
  String? _notice;

  bool get _allowed => canSendBroadcasts(_role);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final String role = await fetchAccountRole();
      if (!mounted) return;
      setState(() {
        _role = role;
        _roleLoaded = true;
      });
      if (!canSendBroadcasts(role)) return;
      await Future.wait(<Future<void>>[_loadEmployees(), _loadHistory()]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _roleLoaded = true;
        _error = error is ApiException ? error.message : '$error';
      });
    }
  }

  Future<void> _loadEmployees() async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) return;
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/people/employees?mine=1',
      token: token,
    );
    final List<_PickEmployee> rows =
        (data['employees'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map((Map row) => Map<String, dynamic>.from(row))
            .where(
              (Map<String, dynamic> row) =>
                  row['status']?.toString() == 'active',
            )
            .map(_PickEmployee.fromJson)
            .where(
              (_PickEmployee row) => row.id.isNotEmpty && row.name.isNotEmpty,
            )
            .toList()
          ..sort(
            (_PickEmployee a, _PickEmployee b) => a.name.compareTo(b.name),
          );
    if (!mounted) return;
    setState(() => _employees = rows);
  }

  Future<void> _loadHistory() async {
    try {
      final List<BroadcastLogRow> rows = await fetchBroadcasts();
      if (!mounted) return;
      setState(() => _history = rows);
    } catch (_) {
      if (!mounted) return;
      setState(() => _history = const <BroadcastLogRow>[]);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final String title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Judul pengumuman wajib diisi.');
      return;
    }
    if (!_everyone && _selected.isEmpty) {
      setState(
        () =>
            _error = 'Pilih minimal satu karyawan, atau ganti ke Semua orang.',
      );
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
      _notice = null;
    });
    try {
      final BroadcastResult result = await sendBroadcast(
        title: title,
        body: _body.text,
        employeeIds: _everyone ? const <String>[] : _selected.toList(),
        ttlSeconds: _ttlSeconds,
      );
      if (!mounted) return;
      setState(() {
        _notice =
            'Terkirim ke ${result.recipients} karyawan '
            '(${result.isEveryone ? 'semua orang' : 'terpilih'}). '
            'Notifikasi lokal muncul saat perangkat memindai line (maks. 2 detik).';
        _title.clear();
        _body.clear();
        _selected.clear();
      });
      await _loadHistory();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error is ApiException
            ? error.message
            : 'Gagal mengirim: $error',
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  List<_PickEmployee> get _matches {
    final List<_PickEmployee> rows = _employees ?? const <_PickEmployee>[];
    final String needle = _search.text.trim().toLowerCase();
    final List<_PickEmployee> filtered = needle.isEmpty
        ? rows
        : rows
              .where(
                (_PickEmployee row) =>
                    row.name.toLowerCase().contains(needle) ||
                    row.code.toLowerCase().contains(needle),
              )
              .toList();
    return filtered.take(30).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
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
                        Text('KOMUNIKASI', style: StarsText.overline),
                        const SizedBox(height: 6),
                        Text(
                          'Notifikasi Send',
                          style: StarsText.display.copyWith(fontSize: 28),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              if (!_roleLoaded)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (!_allowed)
                _restrictedCard()
              else ...<Widget>[
                if (_notice != null) ...<Widget>[
                  _NoticeBanner(
                    text: _notice!,
                    tone: StarsPalette.present,
                    onClose: () => setState(() => _notice = null),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) ...<Widget>[
                  _NoticeBanner(
                    text: _error!,
                    tone: StarsPalette.absent,
                    onClose: () => setState(() => _error = null),
                  ),
                  const SizedBox(height: 12),
                ],
                _composerCard(),
                const SizedBox(height: 24),
                const SectionHeader(
                  title: 'Pengumuman terakhir',
                  eyebrow: 'Riwayat',
                ),
                const SizedBox(height: 10),
                _historyCard(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _restrictedCard() {
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Akses terbatas', style: StarsText.title),
          const SizedBox(height: 6),
          Text(
            'Hanya admin sistem dan admin operasional yang boleh mengirim '
            'pengumuman massal. Akun ini masuk sebagai '
            '${_role.isEmpty ? 'tanpa peran' : _role}.',
            style: StarsText.body.copyWith(color: StarsPalette.inkMuted),
          ),
        ],
      ),
    );
  }

  Widget _composerCard() {
    final int employeeCount = _employees?.length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SectionHeader(
          title: 'Tulis pengumuman',
          eyebrow: 'Notifikasi Send',
        ),
        const SizedBox(height: 10),
        StarsCard(
          radius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _title,
                maxLength: 140,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _error = null),
                style: StarsText.body,
                decoration: const InputDecoration(
                  labelText: 'Judul',
                  hintText: 'Contoh: Rapat koordinasi besok 08.00 di pool',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _body,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                style: StarsText.body,
                decoration: const InputDecoration(
                  labelText: 'Isi pengumuman',
                  hintText:
                      'Tulis detail singkat; tampil di notifikasi perangkat.',
                ),
              ),
              const SizedBox(height: 8),
              Text('Penerima', style: StarsText.label),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _ChoicePill(
                      label: 'Semua orang',
                      selected: _everyone,
                      onTap: () => setState(() => _everyone = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ChoicePill(
                      label: 'Karyawan terpilih',
                      selected: !_everyone,
                      onTap: () => setState(() => _everyone = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Masa aktif di line', style: StarsText.label),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final MapEntry<int, String> option
                      in const <int, String>{
                        3600: '1 jam',
                        21600: '6 jam',
                        86400: '24 jam',
                      }.entries)
                    _ChoicePill(
                      label: option.value,
                      selected: _ttlSeconds == option.key,
                      onTap: () => setState(() => _ttlSeconds = option.key),
                    ),
                ],
              ),
              if (!_everyone) ...<Widget>[
                const SizedBox(height: 14),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  style: StarsText.body,
                  decoration: const InputDecoration(
                    labelText: 'Cari karyawan',
                    hintText: 'Nama atau kode karyawan',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Text(
                      '${_selected.length} dipilih',
                      style: StarsText.label.copyWith(
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() {
                        for (final _PickEmployee row in _matches) {
                          _selected.add(row.id);
                        }
                      }),
                      child: const Text('Pilih semua hasil'),
                    ),
                    TextButton(
                      onPressed: _selected.isEmpty
                          ? null
                          : () => setState(_selected.clear),
                      child: const Text('Kosongkan'),
                    ),
                  ],
                ),
                if (_employees == null)
                  Text(
                    'Memuat karyawan…',
                    style: StarsText.label.copyWith(
                      color: StarsPalette.inkFaint,
                    ),
                  )
                else if (_matches.isEmpty)
                  Text(
                    'Tidak ada karyawan aktif yang cocok.',
                    style: StarsText.label.copyWith(
                      color: StarsPalette.inkFaint,
                    ),
                  )
                else
                  Column(
                    children: <Widget>[
                      for (final _PickEmployee row in _matches)
                        CheckboxListTile(
                          value: _selected.contains(row.id),
                          onChanged: (_) => setState(() {
                            if (!_selected.remove(row.id)) {
                              _selected.add(row.id);
                            }
                          }),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: StarsPalette.primary,
                          title: Text(row.name, style: StarsText.body),
                          subtitle: Text(
                            row.code,
                            style: StarsText.label.copyWith(
                              color: StarsPalette.inkFaint,
                            ),
                          ),
                        ),
                    ],
                  ),
                if (_employees != null && _employees!.length > _matches.length)
                  Text(
                    'Menampilkan ${_matches.length} dari ${_employees!.length} '
                    'karyawan aktif; pakai pencarian untuk yang lain.',
                    style: StarsText.label.copyWith(
                      color: StarsPalette.inkFaint,
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              Text(
                _everyone
                    ? '$employeeCount karyawan aktif akan menerima baris ini.'
                    : '${_selected.length} karyawan dipilih.',
                style: StarsText.label.copyWith(color: StarsPalette.inkMuted),
              ),
              const SizedBox(height: 10),
              ChromeButton(
                label: _sending ? 'Mengirim…' : 'Kirim pengumuman',
                icon: _sending ? null : Icons.campaign_rounded,
                onPressed: _sending ? null : _send,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _historyCard() {
    final List<BroadcastLogRow> rows = _history ?? const <BroadcastLogRow>[];
    if (_history == null) {
      return StarsCard(
        radius: 20,
        padding: const EdgeInsets.all(16),
        child: Text(
          'Memuat riwayat…',
          style: StarsText.body.copyWith(color: StarsPalette.inkMuted),
        ),
      );
    }
    if (rows.isEmpty) {
      return StarsCard(
        radius: 20,
        padding: const EdgeInsets.all(16),
        child: Text(
          'Belum ada pengumuman yang dikirim.',
          style: StarsText.body.copyWith(color: StarsPalette.inkMuted),
        ),
      );
    }
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: Column(
        children: <Widget>[
          for (int index = 0; index < rows.length; index += 1) ...<Widget>[
            if (index > 0) const Hairline(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(rows[index].title, style: StarsText.body),
                      ),
                      StatusBadge(
                        label: rows[index].isEveryone ? 'Semua' : 'Terpilih',
                        color: rows[index].isEveryone
                            ? StarsPalette.primary
                            : StarsPalette.secondary,
                        dense: true,
                      ),
                    ],
                  ),
                  if (rows[index].body?.trim().isNotEmpty == true) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      rows[index].body!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.label.copyWith(
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    '${broadcastTimeLabel(rows[index].createdAt)} · '
                    '${rows[index].recipients} penerima · '
                    '${rows[index].delivered} terbaca',
                    style: StarsText.label.copyWith(
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
        decoration: BoxDecoration(
          color: selected
              ? StarsPalette.primary.withValues(alpha: 0.12)
              : StarsPalette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? StarsPalette.primary : StarsPalette.border,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: StarsText.label.copyWith(
            fontSize: 12,
            color: selected ? StarsPalette.primary : StarsPalette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.text,
    required this.tone,
    required this.onClose,
  });

  final String text;
  final Color tone;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 18, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: StarsText.label.copyWith(
                color: StarsPalette.ink,
                height: 1.4,
              ),
            ),
          ),
          GhostIconButton(icon: Icons.close_rounded, onPressed: onClose),
        ],
      ),
    );
  }
}
