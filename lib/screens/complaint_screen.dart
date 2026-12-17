import 'package:material_ui/material_ui.dart';

import '../core/support_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Aduan karyawan — form kirim + balasan HRD, terhubung ke inbox `/support`
/// di dashboard web lewat `GET/POST /appeals/me`.
class ComplaintScreen extends StatefulWidget {
  const ComplaintScreen({super.key});

  @override
  State<ComplaintScreen> createState() => _ComplaintScreenState();
}

class _ComplaintScreenState extends State<ComplaintScreen> {
  final TextEditingController _message = TextEditingController();

  List<SupportTicket> _tickets = const <SupportTicket>[];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<SupportTicket> tickets = await SupportService.instance
          .listMine();
      if (!mounted) return;
      setState(() {
        _tickets = tickets;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = supportErrorMessage(error);
      });
    }
  }

  Future<void> _submit() async {
    final String text = _message.text.trim();
    if (_sending) return;
    if (text.length < 10) {
      setState(() {
        _formError =
            'Tulis aduan minimal 10 karakter agar HRD paham konteksnya.';
      });
      return;
    }

    setState(() {
      _sending = true;
      _formError = null;
    });
    try {
      await SupportService.instance.create(text);
      if (!mounted) return;
      _message.clear();
      setState(() => _sending = false);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Aduan terkirim ke HRD. Balasan tampil di riwayat aduan.',
            ),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _formError = supportErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final int length = _message.text.trim().length;

    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    GhostIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('LAYANAN', style: StarsText.overline),
                          SizedBox(height: 6),
                          Text('Aduan', style: StarsText.display),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Aduan dikirim ke inbox HRD di dashboard web. Balasan HRD '
                  'muncul di riwayat di bawah.',
                  style: StarsText.body.copyWith(fontSize: 12.5, height: 1.55),
                ),
                const SizedBox(height: 16),
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'TULIS ADUAN',
                        style: StarsText.overline.copyWith(fontSize: 9),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: StarsPalette.surfaceSunken,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: StarsPalette.border),
                        ),
                        child: TextField(
                          controller: _message,
                          minLines: 4,
                          maxLines: 7,
                          maxLength: 2000,
                          onChanged: (_) => setState(() => _formError = null),
                          style: StarsText.body.copyWith(
                            fontSize: 12.5,
                            height: 1.55,
                            color: StarsPalette.ink,
                          ),
                          cursorColor: StarsPalette.primary,
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            counterStyle: StarsText.label.copyWith(
                              fontSize: 9.5,
                              color: StarsPalette.inkFaint,
                            ),
                            hintText:
                                'Jelaskan kendala unit, rute, dokumen, atau '
                                'layanan yang Anda alami...',
                            hintStyle: StarsText.body.copyWith(
                              fontSize: 12.5,
                              height: 1.55,
                              color: StarsPalette.inkFaint,
                            ),
                          ),
                        ),
                      ),
                      if (_formError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 13,
                                color: StarsPalette.absent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _formError!,
                                  style: StarsText.label.copyWith(
                                    fontSize: 10.5,
                                    height: 1.45,
                                    color: StarsPalette.absent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      ChromeButton(
                        label: _sending
                            ? 'Mengirim aduan...'
                            : length < 10
                            ? 'Aduan minimal 10 karakter'
                            : 'Kirim aduan ke HRD',
                        icon: _sending ? null : Icons.send_rounded,
                        onPressed: _sending || length < 10 ? null : _submit,
                        height: 48,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SectionHeader(
                  title: 'Riwayat aduan',
                  eyebrow: 'Balasan HRD',
                  trailing: Text(
                    '${_tickets.length} aduan',
                    style: StarsText.label.copyWith(fontSize: 10.5),
                  ),
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  _ErrorCard(message: _error!, onRetry: _load)
                else if (_tickets.isEmpty)
                  StarsCard(
                    radius: 16,
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Belum ada aduan. Aduan yang Anda kirim akan tampil di '
                      'sini beserta balasan HRD.',
                      style: StarsText.body.copyWith(fontSize: 12),
                    ),
                  )
                else
                  for (final SupportTicket ticket in _tickets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _TicketCard(ticket: ticket),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket});

  final SupportTicket ticket;

  static const List<String> _months = <String>[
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

  String _date(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.day} ${_months[value.month - 1]} ${value.year} · '
        '${two(value.hour)}.${two(value.minute)}';
  }

  Color get _tone => switch (ticket.status) {
    'in_progress' => StarsPalette.primary,
    'resolved' => StarsPalette.present,
    'rejected' => StarsPalette.absent,
    _ => StarsPalette.late,
  };

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  ticket.kindLabel,
                  style: StarsText.title.copyWith(fontSize: 13),
                ),
              ),
              StatusBadge(label: ticket.statusLabel, color: _tone, dense: true),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            _date(ticket.createdAt),
            style: StarsText.label.copyWith(
              fontSize: 10,
              color: StarsPalette.inkFaint,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            ticket.message,
            style: StarsText.body.copyWith(fontSize: 12, height: 1.55),
          ),
          if (ticket.note != null &&
              ticket.note!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: _tone.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: _tone.withValues(alpha: 0.20)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(Icons.support_agent_rounded, size: 13, color: _tone),
                      const SizedBox(width: 5),
                      Text(
                        ticket.handledByName == null
                            ? 'Balasan HRD'
                            : 'Balasan ${ticket.handledByName}',
                        style: StarsText.label.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _tone,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ticket.note!,
                    style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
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

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: StarsPalette.absent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: StarsText.body.copyWith(fontSize: 11.5),
            ),
          ),
          TextButton(
            onPressed: () => onRetry(),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
