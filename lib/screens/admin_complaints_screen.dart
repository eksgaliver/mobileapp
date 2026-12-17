import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/connectivity_service.dart';
import '../core/formatters.dart';
import '../core/support_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Data aduan untuk workspace super admin: inbox HRD (`GET /appeals`) yang
/// memuat seluruh aduan tenant (super admin membaca semua perusahaan).
class AdminComplaintsScreen extends StatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  State<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends State<AdminComplaintsScreen>
    with ConnectionRecovery<AdminComplaintsScreen> {
  List<SupportTicket>? _tickets;
  String? _error;
  String _status = 'all';

  static const List<({String key, String label})> _filters =
      <({String key, String label})>[
        (key: 'all', label: 'Semua'),
        (key: 'open', label: 'Baru'),
        (key: 'in_progress', label: 'Diproses'),
        (key: 'resolved', label: 'Selesai'),
        (key: 'rejected', label: 'Ditolak'),
      ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: inbox dimuat ulang otomatis.
  @override
  void onConnectionRestored() => _load();

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final List<SupportTicket> rows = await SupportService.instance.listAll();
      if (!mounted) return;
      setState(() => _tickets = rows);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _tickets = const <SupportTicket>[];
        _error = supportErrorMessage(error);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _tickets = const <SupportTicket>[];
        _error = 'Data aduan tidak dapat dimuat: $error';
      });
    }
  }

  List<SupportTicket> get _visible {
    final List<SupportTicket> rows = _tickets ?? const <SupportTicket>[];
    final List<SupportTicket> filtered = List<SupportTicket>.of(
      _status == 'all'
          ? rows
          : rows.where((SupportTicket row) => row.status == _status),
    );
    return filtered..sort(
      (SupportTicket a, SupportTicket b) => b.createdAt.compareTo(a.createdAt),
    );
  }

  int _countFor(String status) {
    final List<SupportTicket> rows = _tickets ?? const <SupportTicket>[];
    return status == 'all'
        ? rows.length
        : rows.where((SupportTicket row) => row.status == status).length;
  }

  @override
  Widget build(BuildContext context) {
    final bool loading = _tickets == null && _error == null;
    final List<SupportTicket> rows = _visible;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 132),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: <Widget>[
            Text('SUPER ADMIN', style: StarsText.overline),
            const SizedBox(height: 6),
            Text('Data aduan', style: StarsText.display.copyWith(fontSize: 26)),
            const SizedBox(height: 4),
            Text(
              'Aduan karyawan yang masuk ke inbox HRD, lintas perusahaan.',
              style: StarsText.body.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final ({String key, String label}) filter in _filters)
                  _StatusChip(
                    label: '${filter.label} (${_countFor(filter.key)})',
                    active: _status == filter.key,
                    onTap: () => setState(() => _status = filter.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...<Widget>[
              if (_error != null) ...<Widget>[
                StarsCard(
                  radius: 18,
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.wifi_off_rounded,
                        size: 18,
                        color: StarsPalette.absent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: StarsText.body.copyWith(fontSize: 12),
                        ),
                      ),
                      TextButton(onPressed: _load, child: const Text('Ulangi')),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (rows.isEmpty)
                StarsCard(
                  radius: 18,
                  child: Column(
                    children: <Widget>[
                      const Icon(
                        Icons.forum_outlined,
                        size: 26,
                        color: StarsPalette.inkFaint,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Tidak ada aduan pada filter ini.',
                        style: StarsText.body.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                )
              else
                for (final SupportTicket ticket in rows) ...<Widget>[
                  _TicketCard(ticket: ticket),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ),
      ),
    );
  }
}

Color _statusTone(String status) => switch (status) {
  'in_progress' => StarsPalette.primary,
  'resolved' => StarsPalette.present,
  'rejected' => StarsPalette.absent,
  _ => StarsPalette.late,
};

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? StarsPalette.primary.withValues(alpha: 0.10)
              : StarsPalette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? StarsPalette.primary.withValues(alpha: 0.40)
                : StarsPalette.border,
          ),
        ),
        child: Text(
          label,
          style: StarsText.label.copyWith(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? StarsPalette.primary : StarsPalette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket});

  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) {
    final Color tone = _statusTone(ticket.status);
    final String created =
        '${formatShortDate(ticket.createdAt)} · ${formatClock(ticket.createdAt)}';
    final String company = (ticket.companyName ?? ticket.companyCode ?? '')
        .trim();
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(
                label: ticket.kindLabel,
                color: StarsPalette.chromeMid,
                dense: true,
              ),
              const SizedBox(width: 8),
              StatusBadge(label: ticket.statusLabel, color: tone, dense: true),
              const Spacer(),
              Text(
                created,
                style: StarsText.label.copyWith(
                  fontSize: 10,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
          if (company.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.apartment_rounded,
                  size: 12,
                  color: StarsPalette.inkFaint,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    company,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.label.copyWith(
                      fontSize: 10,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Text(ticket.message, style: StarsText.body.copyWith(fontSize: 12.5)),
          if ((ticket.note ?? '').trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
              decoration: BoxDecoration(
                color: StarsPalette.surfaceSunken,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: StarsPalette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'CATATAN HRD',
                    style: StarsText.overline.copyWith(
                      fontSize: 8.5,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ticket.note!.trim(),
                    style: StarsText.body.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
          if ((ticket.handledByName ?? '').trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Ditangani ${ticket.handledByName!.trim()}',
              style: StarsText.label.copyWith(
                fontSize: 10,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
