import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/auth_service.dart';
import '../core/connectivity_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

class _LeavePolicy {
  const _LeavePolicy(this.title, this.days, this.note);
  final String title;
  final String days;
  final String note;
}

const List<_LeavePolicy> _policies = <_LeavePolicy>[
  _LeavePolicy(
    'Cuti tahunan',
    '12 hari kerja',
    'Setelah 12 bulan kerja terus-menerus. UU 13/2003 Pasal 79; UU 6/2023.',
  ),
  _LeavePolicy(
    'Cuti melahirkan',
    '3 bulan',
    '1,5 bulan sebelum dan 1,5 bulan setelah melahirkan. Pasal 82.',
  ),
  _LeavePolicy('Cuti keguguran', '1,5 bulan', 'Sesuai UU 13/2003 Pasal 82.'),
  _LeavePolicy(
    'Istri melahirkan / keguguran',
    '2 hari',
    'Upah penuh. Pasal 93 ayat (4).',
  ),
  _LeavePolicy('Menikah', '3 hari', 'Upah penuh. Pasal 93 ayat (3).'),
  _LeavePolicy('Menikahkan anak', '2 hari', 'Upah penuh. Pasal 93 ayat (3).'),
  _LeavePolicy(
    'Khitan / baptis anak',
    '2 hari',
    'Upah penuh. Pasal 93 ayat (3).',
  ),
  _LeavePolicy(
    'Kematian istri / anak / orang tua / mertua',
    '2 hari',
    'Upah penuh. Pasal 93 ayat (3).',
  ),
  _LeavePolicy(
    'Kematian anggota keluarga serumah',
    '1 hari',
    'Upah penuh. Pasal 93 ayat (3).',
  ),
  _LeavePolicy('Cuti haid', '2 hari', 'Hari pertama dan kedua. Pasal 81.'),
  _LeavePolicy(
    'Ibadah yang diperintahkan agama',
    'Sesuai ketentuan',
    'Contoh haji; mengikuti kebijakan perusahaan dan PP 36/2021.',
  ),
];

const List<({String value, String label})> _requestTypes =
    <({String value, String label})>[
      (value: 'cuti', label: 'Cuti'),
      (value: 'wfh', label: 'WFH'),
      (value: 'dinas_luar', label: 'Dinas luar'),
      (value: 'sakit', label: 'Izin sakit'),
      (value: 'koreksi_absen', label: 'Koreksi absen'),
      (value: 'lembur', label: 'Lembur'),
      (value: 'reimbursement', label: 'Reimbursement'),
      (value: 'izin_melahirkan', label: 'Izin melahirkan'),
      (value: 'izin_berduka', label: 'Izin berduka'),
      (value: 'izin_lainnya', label: 'Izin lainnya'),
      (value: 'penggantian_data', label: 'Penggantian data'),
    ];

String _typeLabel(String value) => _requestTypes
    .firstWhere(
      (({String value, String label}) type) => type.value == value,
      orElse: () => (value: value, label: value),
    )
    .label;

/// Cuti dan izin: kuota berjalan, ringkasan hak menurut UU Ketenagakerjaan,
/// dan formulir pengajuan ke `/attendance/requests`.
class LeaveScreen extends StatefulWidget {
  const LeaveScreen({super.key, this.initialType, this.appeal});

  /// Preselect a request type, e.g. `koreksi_absen` from the Linimasa screen.
  final String? initialType;

  /// Bukti linimasa untuk koreksi absen: `{action, latitude, longitude, at,
  /// accuracy, source: 'timeline'}` — dibaca halaman Pengajuan & approval web.
  final Map<String, dynamic>? appeal;

  @override
  State<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends State<LeaveScreen>
    with ConnectionRecovery<LeaveScreen> {
  String? _employeeId;
  int _entitled = 12;
  int _used = 0;
  int _remaining = 12;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  String? _notice;

  String _type = 'cuti';
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now().add(const Duration(days: 1));
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _overtime = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _fieldName = TextEditingController();
  final TextEditingController _fieldValue = TextEditingController();

  @override
  void initState() {
    super.initState();
    final String? initial = widget.initialType;
    if (initial != null &&
        _requestTypes.any(
          (({String value, String label}) type) => type.value == initial,
        )) {
      _type = initial;
      // Koreksi absensi biasanya untuk satu hari; samakan awal & akhir.
      if (initial == 'koreksi_absen') _end = _start;
    }
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    _overtime.dispose();
    _amount.dispose();
    _fieldName.dispose();
    _fieldValue.dispose();
    super.dispose();
  }

  /// Sinyal pulih: saldo & pengajuan cuti dimuat ulang otomatis.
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
      final Map<String, dynamic> balances = await ApiClient.instance.getJson(
        '/attendance/leave-balances',
        token: token,
      );
      final List<dynamic> rows =
          balances['balances'] as List<dynamic>? ?? const <dynamic>[];
      final Map<String, dynamic>? row = rows.whereType<Map>().isEmpty
          ? null
          : Map<String, dynamic>.from(rows.whereType<Map>().first);
      if (!mounted) return;
      setState(() {
        _employeeId = principal['employeeId']?.toString();
        _entitled = (row?['entitled'] as num?)?.toInt() ?? 12;
        _used = (row?['used'] as num?)?.toInt() ?? 0;
        _remaining = ((row?['entitled'] as num?)?.toInt() ?? 12) - _used;
        if (_remaining < 0) _remaining = 0;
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
        _error = 'Data cuti tidak dapat dimuat: $error';
      });
    }
  }

  String _iso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  int get _days => _end.difference(_start).inDays + 1;

  Future<void> _pickDate({required bool start}) async {
    final DateTime initial = start ? _start : _end;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked.isBefore(_start) ? _start : picked;
      }
    });
  }

  double? _number(TextEditingController controller) => double.tryParse(
    controller.text.trim().replaceAll('.', '').replaceAll(',', '.'),
  );

  Future<void> _submit() async {
    if (_sending) return;
    if (_employeeId == null || _employeeId!.isEmpty) {
      setState(() => _error = 'Akun ini tidak terhubung ke data karyawan.');
      return;
    }
    if (_days < 1) {
      setState(
        () => _error = 'Tanggal selesai tidak boleh sebelum tanggal mulai.',
      );
      return;
    }
    if (_type == 'cuti' && _days > _remaining) {
      setState(
        () => _error =
            'Sisa cuti tahunan $_remaining hari, pengajuan $_days hari.',
      );
      return;
    }
    if (_type == 'lembur') {
      final double? hours = _number(_overtime);
      if (hours == null || hours <= 0 || hours > 24) {
        setState(() => _error = 'Isi jam lembur antara 0 dan 24 jam.');
        return;
      }
    }
    if (_type == 'reimbursement') {
      final double? amount = _number(_amount);
      if (amount == null || amount <= 0) {
        setState(() => _error = 'Isi nominal reimbursement lebih dari 0.');
        return;
      }
    }
    if (_type == 'penggantian_data' &&
        (_fieldName.text.trim().isEmpty || _fieldValue.text.trim().isEmpty)) {
      setState(() => _error = 'Isi data yang diubah dan nilai barunya.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _notice = null;
    });
    try {
      final String? token = await AuthTokenStore.instance.readToken();
      if (token == null || token.isEmpty) {
        throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
      }
      final Map<String, Object?> body = <String, Object?>{
        'employeeId': _employeeId,
        'type': _type,
        'startDate': _iso(_start),
        'endDate': _iso(_end),
        'reason': _reason.text.trim(),
        if (_type == 'lembur') 'overtimeHours': _number(_overtime) ?? 0,
        if (_type == 'reimbursement') 'amount': _number(_amount) ?? 0,
      };
      // `payload` mengikuti skema `/attendance/requests`: penggantian data
      // memakai field/value; koreksi absen dari linimasa menambahkan appeal.
      final Map<String, Object?> payload = <String, Object?>{};
      if (_type == 'penggantian_data') {
        payload['field'] = _fieldName.text.trim();
        payload['value'] = _fieldValue.text.trim();
      }
      final Map<String, dynamic>? appeal = widget.appeal;
      if (appeal != null && _type == 'koreksi_absen') {
        payload['field'] = payload['field'] ?? '';
        payload['value'] = payload['value'] ?? '';
        payload['appeal'] = appeal;
      }
      if (payload.isNotEmpty) body['payload'] = payload;
      await ApiClient.instance.postJson(
        '/attendance/requests',
        token: token,
        body: body,
      );
      if (!mounted) return;
      setState(() {
        _notice =
            'Pengajuan ${_typeLabel(_type)} terkirim dan menunggu persetujuan atasan.';
        _reason.clear();
        _overtime.clear();
        _amount.clear();
        _fieldName.clear();
        _fieldValue.clear();
        _sending = false;
      });
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'Pengajuan gagal: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final double progress = _entitled <= 0
        ? 0
        : (_remaining / _entitled).clamp(0, 1);
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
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
                          'Cuti, izin & lainnya',
                          style: StarsText.display.copyWith(fontSize: 22),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                StarsCard(
                  radius: 20,
                  padding: const EdgeInsets.all(16),
                  gradient: StarsPalette.origamiSoft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            'Cuti tahunan',
                            style: StarsText.title.copyWith(fontSize: 14),
                          ),
                          const Spacer(),
                          StatusBadge(
                            label: '$_remaining / $_entitled hari',
                            color: StarsPalette.primary,
                            dense: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: StarsPalette.border,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            StarsPalette.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Terpakai $_used hari · sisa $_remaining hari pada siklus ini.',
                        style: StarsText.body.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                _Notice(text: _error!, tone: StarsPalette.absent),
              ],
              if (_notice != null) ...<Widget>[
                const SizedBox(height: 12),
                _Notice(text: _notice!, tone: StarsPalette.present),
              ],
              const SizedBox(height: 18),
              Text('AJUKAN', style: StarsText.overline.copyWith(fontSize: 9.5)),
              const SizedBox(height: 8),
              StarsCard(
                radius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _requestTypes
                          .map(
                            (({String value, String label}) type) => ChoiceChip(
                              label: Text(type.label),
                              selected: _type == type.value,
                              onSelected: (_) =>
                                  setState(() => _type = type.value),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _DateField(
                            label: 'Mulai',
                            value: _start,
                            onTap: () => _pickDate(start: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DateField(
                            label: 'Selesai',
                            value: _end,
                            onTap: () => _pickDate(start: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _type == 'lembur'
                          ? 'Isi jam lembur yang diajukan (maks. 24 jam).'
                          : _type == 'reimbursement'
                          ? 'Isi nominal penggantian yang diajukan.'
                          : _type == 'penggantian_data'
                          ? 'Tanggal berlaku penggantian data.'
                          : 'Durasi $_days hari. Pengajuan cuti tahunan tidak boleh melebihi sisa kuota.',
                      style: StarsText.label.copyWith(fontSize: 10.5),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _reason,
                      maxLines: 3,
                      style: StarsText.body.copyWith(fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Alasan / keterangan (opsional)',
                      ),
                    ),
                    if (_type == 'lembur') ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _overtime,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: StarsText.body.copyWith(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'Jam lembur (mis. 2,5)',
                          prefixIcon: Icon(Icons.timer_outlined, size: 18),
                        ),
                      ),
                    ],
                    if (_type == 'reimbursement') ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _amount,
                        keyboardType: TextInputType.number,
                        style: StarsText.body.copyWith(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'Nominal reimbursement (Rp)',
                          prefixIcon: Icon(Icons.payments_outlined, size: 18),
                        ),
                      ),
                    ],
                    if (_type == 'penggantian_data') ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _fieldName,
                        style: StarsText.body.copyWith(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'Data yang diubah (mis. nomor rekening)',
                          prefixIcon: Icon(Icons.edit_note_rounded, size: 18),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _fieldValue,
                        style: StarsText.body.copyWith(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'Nilai baru',
                          prefixIcon: Icon(Icons.sync_alt_rounded, size: 18),
                        ),
                      ),
                    ],
                    if (widget.appeal != null &&
                        _type == 'koreksi_absen') ...<Widget>[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: StarsPalette.present.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: StarsPalette.present.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Icon(
                              Icons.timeline_rounded,
                              size: 16,
                              color: StarsPalette.present,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Bukti linimasa: '
                                '${widget.appeal!['action'] == 'clock_out' ? 'Keluar' : 'Masuk'} · '
                                '${widget.appeal!['at']} · '
                                '±${((widget.appeal!['accuracy'] as num?) ?? 0).round()} m',
                                style: StarsText.label.copyWith(
                                  fontSize: 10.5,
                                  color: StarsPalette.present,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ChromeButton(
                      label: _sending ? 'Mengirim…' : 'Ajukan',
                      icon: _sending ? null : Icons.send_rounded,
                      onPressed: _sending ? null : _submit,
                      height: 48,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'HAK MENURUT UU KETENAGAKERJAAN',
                style: StarsText.overline.copyWith(fontSize: 9.5),
              ),
              const SizedBox(height: 6),
              Text(
                'Ringkasan hak minimum. Perusahaan dapat memberikan ketentuan yang lebih baik; '
                'pengajuan tetap mengikuti persetujuan atasan.',
                style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
              ),
              const SizedBox(height: 10),
              ..._policies.map(
                (_LeavePolicy policy) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: StarsCard(
                    radius: 14,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                policy.title,
                                style: StarsText.title.copyWith(fontSize: 12.5),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                policy.note,
                                style: StarsText.body.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        StatusBadge(
                          label: policy.days,
                          color: StarsPalette.chromeMid,
                          dense: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: StarsPalette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StarsPalette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label.toUpperCase(),
              style: StarsText.overline.copyWith(
                fontSize: 8.5,
                color: StarsPalette.inkFaint,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                const Icon(Icons.calendar_today_rounded, size: 13),
                const SizedBox(width: 6),
                Text(
                  '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}',
                  style: StarsText.title.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.tone});

  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: StarsText.body.copyWith(fontSize: 12, color: tone),
      ),
    );
  }
}
