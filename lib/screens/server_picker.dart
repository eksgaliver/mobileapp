import 'package:material_ui/material_ui.dart';

import '../core/api_config.dart';
import '../core/server_health.dart';
import '../core/theme.dart';

/// Pemilih server ERP. Mengembalikan server yang dipilih, atau null bila
/// pengguna menutup sheet tanpa memilih. Hanya nama server yang tampil —
/// alamat API tidak pernah ditampilkan ke pengguna.
Future<ApiServer?> showServerPicker(
  BuildContext context, {
  required String selectedId,
}) {
  return showModalBottomSheet<ApiServer>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) =>
        _ServerSheet(selectedId: selectedId),
  );
}

class _ServerSheet extends StatefulWidget {
  const _ServerSheet({required this.selectedId});

  final String selectedId;

  @override
  State<_ServerSheet> createState() => _ServerSheetState();
}

class _ServerSheetState extends State<_ServerSheet> {
  late Map<String, Future<ServerHealth>> _apiChecks;
  late Map<String, Future<ServerHealth>> _lineChecks;

  @override
  void initState() {
    super.initState();
    _apiChecks = _startApiChecks();
    _lineChecks = _startLineChecks();
  }

  Map<String, Future<ServerHealth>> _startApiChecks() {
    return <String, Future<ServerHealth>>{
      for (final ApiServer server in ApiConfig.servers)
        server.id: checkServerHealth(server.baseUrl),
    };
  }

  Map<String, Future<ServerHealth>> _startLineChecks() {
    return <String, Future<ServerHealth>>{
      for (final ApiServer server in ApiConfig.servers)
        server.id: checkServerHealth(
          ApiConfig.notificationLineUrlFor(server),
          fallbackToRoot: false,
        ),
    };
  }

  void _recheck() {
    setState(() {
      _apiChecks = _startApiChecks();
      _lineChecks = _startLineChecks();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
        22 + MediaQuery.paddingOf(context).bottom,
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
          const Text('SERVER API', style: StarsText.overline),
          const SizedBox(height: 6),
          Text(
            'Pilih server ERP',
            style: StarsText.headline.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 5),
          Text(
            'Pilih server yang dipakai aplikasi. Mengganti server menghapus '
            'sesi login di perangkat ini.',
            style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
          ),
          const SizedBox(height: 14),
          for (final ApiServer server in ApiConfig.servers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ServerTile(
                server: server,
                selected: server.id == widget.selectedId,
                apiHealth: _apiChecks[server.id]!,
                lineHealth: _lineChecks[server.id]!,
                onTap: () => Navigator.of(context).pop(server),
              ),
            ),
          const SizedBox(height: 2),
          Row(
            children: <Widget>[
              TextButton(
                onPressed: _recheck,
                style: TextButton.styleFrom(
                  foregroundColor: StarsPalette.primary,
                  minimumSize: const Size(0, 34),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Cek ulang'),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: StarsPalette.inkMuted,
                  minimumSize: const Size(0, 34),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Batal'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ServerTile extends StatelessWidget {
  const _ServerTile({
    required this.server,
    required this.selected,
    required this.apiHealth,
    required this.lineHealth,
    required this.onTap,
  });

  final ApiServer server;
  final bool selected;
  final Future<ServerHealth> apiHealth;
  final Future<ServerHealth> lineHealth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFEDF4FF)
              : StarsPalette.surfaceSunken,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? StarsPalette.primary : StarsPalette.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: StarsPalette.border),
              ),
              child: Icon(
                Icons.dns_rounded,
                size: 18,
                color: selected ? StarsPalette.primary : StarsPalette.inkMuted,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    server.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.title.copyWith(
                      fontSize: 13,
                      color: selected
                          ? StarsPalette.primaryDeep
                          : StarsPalette.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      _HealthChip(label: 'API', future: apiHealth),
                      _HealthChip(label: 'Notif', future: lineHealth),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
              color: selected
                  ? StarsPalette.primary
                  : StarsPalette.borderStrong,
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip status `/health` satu endpoint: abu saat memeriksa, hijau/merah setelahnya.
class _HealthChip extends StatelessWidget {
  const _HealthChip({required this.label, required this.future});

  final String label;
  final Future<ServerHealth> future;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ServerHealth>(
      future: future,
      builder: (BuildContext context, AsyncSnapshot<ServerHealth> snapshot) {
        final bool pending = snapshot.connectionState != ConnectionState.done;
        final ServerHealth? health = snapshot.data;
        final Color color = pending
            ? StarsPalette.inkFaint
            : health?.ok == true
            ? StarsPalette.present
            : StarsPalette.absent;
        final String text = pending
            ? '$label memeriksa…'
            : '$label ${health?.summary ?? 'gagal'}';

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: 0.32)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                text,
                style: StarsText.label.copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
