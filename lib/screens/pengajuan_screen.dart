import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/auth_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'leave_screen.dart';

/// Jenis & label pengajuan — sama persis dengan halaman "Pengajuan &
/// approval" di dashboard Next.js.
const Map<String, String> requestLabels = <String, String>{
  'cuti': 'Cuti',
  'wfh': 'WFH',
  'dinas_luar': 'Dinas luar',
  'sakit': 'Izin sakit',
  'koreksi_absen': 'Koreksi absen',
  'lembur': 'Lembur',
  'reimbursement': 'Reimbursement',
  'izin_melahirkan': 'Izin melahirkan',
  'izin_berduka': 'Izin berduka',
  'izin_lainnya': 'Izin lainnya',
  'penggantian_data': 'Penggantian data',
};

Color _toneFor(String type) {
  switch (type) {
    case 'dinas_luar':
    case 'sakit':
      return StarsPalette.late;
    case 'lembur':
      return StarsPalette.present;
    case 'reimbursement':
      return StarsPalette.absent;
    case 'koreksi_absen':
    case 'izin_berduka':
    case 'izin_lainnya':
      return StarsPalette.inkMuted;
    default:
      return StarsPalette.primary;
  }
}

String _statusLabel(String status, Map<String, dynamic> row) {
  switch (status) {
    case 'approved':
      return 'Disetujui';
    case 'rejected':
      return 'Ditolak';
    case 'cancelled':
      return 'Dibatalkan';
    default:
      final bool waitingSupervisor =
          row['supervisorId'] != null && row['approvedAt'] == null;
      return waitingSupervisor ? 'Menunggu atasan' : 'Menunggu HR';
  }
}

Color _statusTone(String status) {
  switch (status) {
    case 'approved':
      return StarsPalette.present;
    case 'rejected':
      return StarsPalette.absent;
    case 'cancelled':
      return StarsPalette.inkMuted;
    default:
      return StarsPalette.late;
  }
}

String _valueText(Map<String, dynamic> row) {
  final String type = row['type']?.toString() ?? '';
  final Map<String, dynamic> payload = row['payload'] is Map
      ? Map<String, dynamic>.from(row['payload'] as Map)
      : const <String, dynamic>{};
  if (type == 'penggantian_data') {
    return '${payload['field'] ?? 'data'} → ${payload['value'] ?? '—'}';
  }
  if (type == 'lembur') return '${row['overtimeHours'] ?? '—'} jam';
  if (type == 'reimbursement') {
    final num amount = (row['amount'] as num?) ?? 0;
    return 'Rp ${amount.toInt().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (Match m) => '${m[1]}.')}';
  }
  return '${row['leaveDays'] ?? 1} hari';
}

/// Pengajuan: daftar pengajuan milik sendiri + antrean persetujuan (bila
/// akun ini atasan), mengikuti tabel "Pengajuan & approval" di Next.js.
class PengajuanScreen extends StatefulWidget {
  const PengajuanScreen({super.key});

  @override
  State<PengajuanScreen> createState() => _PengajuanScreenState();
}

class _PengajuanScreenState extends State<PengajuanScreen> {
  List<Map<String, dynamic>> _mine = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _inbox = <Map<String, dynamic>>[];
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final String? token = await AuthTokenStore.instance.readToken();
      if (token == null || token.isEmpty) {
        throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
      }
      final Map<String, dynamic> me = await ApiClient.instance.getJson(
        '/auth/me',
        token: token,
      );
      final Map<String, dynamic> principal = me['principal'] is Map
          ? Map<String, dynamic>.from(me['principal'] as Map)
          : const <String, dynamic>{};
      final String? employeeId = principal['employeeId']?.toString();
      final List<Map<String, dynamic>> mine = <Map<String, dynamic>>[];
      final List<Map<String, dynamic>> inbox = <Map<String, dynamic>>[];
      if (employeeId != null && employeeId.isNotEmpty) {
        final Map<String, dynamic> own = await ApiClient.instance.getJson(
          '/attendance/requests?employeeId=$employeeId',
          token: token,
        );
        for (final dynamic row in (own['requests'] as List<dynamic>? ?? [])) {
          if (row is Map) mine.add(Map<String, dynamic>.from(row));
        }
      }
      final Map<String, dynamic> queue = await ApiClient.instance.getJson(
        '/attendance/requests',
        token: token,
      );
      for (final dynamic row in (queue['requests'] as List<dynamic>? ?? [])) {
        if (row is! Map) continue;
        final Map<String, dynamic> entry = Map<String, dynamic>.from(row);
        if (entry['status'] != 'pending') continue;
        if (mine.any(
          (Map<String, dynamic> item) => item['id'] == entry['id'],
        )) {
          continue;
        }
        inbox.add(entry);
      }
      if (!mounted) return;
      setState(() {
        _mine = mine.reversed.toList();
        _inbox = inbox;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Pengajuan tidak dapat dimuat: $error';
      });
    }
  }

  Future<void> _decide(Map<String, dynamic> row, bool approved) async {
    if (_busyId != null) return;
    setState(() => _busyId = row['id']?.toString());
    try {
      final String? token = await AuthTokenStore.instance.readToken();
      if (token == null || token.isEmpty) {
        throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
      }
      await ApiClient.instance.postJson(
        '/attendance/requests/${row['id']}/approve',
        token: token,
        body: <String, Object?>{'approved': approved},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approved ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.',
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busyId = null);
      await _load();
    }
  }

  Future<void> _create({String? type}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => LeaveScreen(initialType: type)),
    );
    await _load();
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      splashRadius: 20,
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('PENGAJUAN', style: StarsText.overline),
                          const SizedBox(height: 3),
                          Text(
                            'Pengajuan & approval',
                            style: StarsText.display.copyWith(fontSize: 22),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Buat pengajuan',
                      onPressed: () => _create(),
                      icon: const Icon(Icons.add_circle_rounded, size: 22),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Cuti, WFH, dinas luar, sakit, koreksi absen, lembur, dan '
                  'reimbursement. Kepala Divisi menyetujui, lalu Admin HR '
                  'memvalidasi.',
                  style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
                ),
                const SizedBox(height: 14),
                ChromeButton(
                  label: 'Buat pengajuan',
                  icon: Icons.edit_note_rounded,
                  onPressed: () => _create(),
                  height: 46,
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...<Widget>[
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _Notice(text: _error!),
                  ],
                  if (_inbox.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 18),
                    Text(
                      'MENUNGGU PERSETUJUAN SAYA',
                      style: StarsText.overline.copyWith(fontSize: 9.5),
                    ),
                    const SizedBox(height: 8),
                    ..._inbox.map(
                      (Map<String, dynamic> row) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RequestCard(
                          row: row,
                          busy: _busyId == row['id']?.toString(),
                          actions: Row(
                            children: <Widget>[
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _busyId == null
                                      ? () => _decide(row, false)
                                      : null,
                                  child: const Text('Tolak'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _busyId == null
                                      ? () => _decide(row, true)
                                      : null,
                                  child: const Text('Setujui'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'PENGAJUAN SAYA',
                    style: StarsText.overline.copyWith(fontSize: 9.5),
                  ),
                  const SizedBox(height: 8),
                  if (_mine.isEmpty)
                    StarsCard(
                      radius: 18,
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Belum ada pengajuan. Tekan "Buat pengajuan" untuk '
                        'mengajukan cuti, izin, koreksi absen, lembur, atau '
                        'reimbursement.',
                        style: StarsText.body.copyWith(
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    )
                  else
                    ..._mine.map(
                      (Map<String, dynamic> row) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RequestCard(row: row),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.row, this.actions, this.busy = false});

  final Map<String, dynamic> row;
  final Widget? actions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final String type = row['type']?.toString() ?? '';
    final Map<String, dynamic> payload = row['payload'] is Map
        ? Map<String, dynamic>.from(row['payload'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic>? appeal = payload['appeal'] is Map
        ? Map<String, dynamic>.from(payload['appeal'] as Map)
        : null;
    final DateTime? appealAt = appeal == null
        ? null
        : DateTime.tryParse(appeal['at']?.toString() ?? '')?.toLocal();
    final String status = row['status']?.toString() ?? 'pending';
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(
                label: requestLabels[type] ?? type,
                color: _toneFor(type),
                dense: true,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${row['startDate'] ?? '—'} → ${row['endDate'] ?? '—'}',
                  style: StarsText.label.copyWith(fontSize: 10.5),
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  row['requesterName']?.toString() ?? 'Saya',
                  style: StarsText.title.copyWith(fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: _statusLabel(status, row),
                color: _statusTone(status),
                dense: true,
              ),
            ],
          ),
          if ((row['requesterCode'] ?? '').toString().isNotEmpty)
            Text(
              row['requesterCode'].toString(),
              style: StarsText.label.copyWith(fontSize: 9.5),
            ),
          const SizedBox(height: 6),
          Text(_valueText(row), style: StarsText.body.copyWith(fontSize: 11.5)),
          if (appeal != null && appealAt != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '${appeal['action'] == 'clock_in' ? 'Masuk' : 'Keluar'} · '
              '${appealAt.day.toString().padLeft(2, '0')} '
              '${_month(appealAt.month)} '
              '${appealAt.hour.toString().padLeft(2, '0')}:'
              '${appealAt.minute.toString().padLeft(2, '0')} WIB',
              style: StarsText.body.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${((appeal['latitude'] as num?) ?? 0).toStringAsFixed(5)}, '
              '${((appeal['longitude'] as num?) ?? 0).toStringAsFixed(5)}'
              '${(appeal['accuracy'] as num?) != null ? ' · ±${(appeal['accuracy'] as num).round()} m' : ''}',
              style: StarsText.label.copyWith(fontSize: 9.5),
            ),
            const SizedBox(height: 4),
            const StatusBadge(
              label: 'Bukti linimasa',
              color: StarsPalette.primary,
              dense: true,
            ),
          ],
          if ((row['reason'] ?? '').toString().isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              row['reason'].toString(),
              style: StarsText.body.copyWith(fontSize: 11),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (actions != null) ...<Widget>[
            const SizedBox(height: 10),
            if (busy)
              const Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              actions!,
          ],
        ],
      ),
    );
  }
}

String _month(int month) {
  const List<String> names = <String>[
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
  return names[(month - 1).clamp(0, 11)];
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: StarsPalette.absent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: StarsText.body.copyWith(
          fontSize: 11.5,
          color: StarsPalette.absent,
        ),
      ),
    );
  }
}
