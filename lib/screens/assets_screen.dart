import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/connectivity_service.dart';
import '../core/employee_assets.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Daftar aset yang sedang dipegang karyawan yang login.
class AssetsScreen extends StatefulWidget {
  const AssetsScreen({super.key});

  @override
  State<AssetsScreen> createState() => _AssetsScreenState();
}

class _AssetsScreenState extends State<AssetsScreen>
    with ConnectionRecovery<AssetsScreen> {
  List<EmployeeAsset>? _assets;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: daftar aset dimuat ulang otomatis.
  @override
  void onConnectionRestored() {
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final List<EmployeeAsset> rows = await fetchMyAssets();
      if (!mounted) return;
      setState(() => _assets = rows);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _assets = const <EmployeeAsset>[];
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _assets = const <EmployeeAsset>[];
        _error = 'Aset tidak dapat dimuat: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String query = _query.trim().toLowerCase();
    final List<EmployeeAsset> rows = (_assets ?? const <EmployeeAsset>[])
        .where(
          (EmployeeAsset asset) =>
              query.isEmpty ||
              [
                asset.name,
                asset.code,
                asset.serialNumber,
                asset.description,
                asset.category,
              ].whereType<String>().any(
                (String value) => value.toLowerCase().contains(query),
              ),
        )
        .toList();

    final Map<String, List<EmployeeAsset>> grouped =
        <String, List<EmployeeAsset>>{};
    for (final EmployeeAsset asset in rows) {
      final String key = asset.category?.trim().isNotEmpty == true
          ? asset.category!.trim()
          : 'Lainnya';
      grouped.putIfAbsent(key, () => <EmployeeAsset>[]).add(asset);
    }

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
              _Header(count: rows.length),
              const SizedBox(height: 14),
              TextField(
                onChanged: (String value) => setState(() => _query = value),
                style: StarsText.body.copyWith(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Cari nama, kode, serial, atau pelat…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 16),
              if (_error != null)
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _error!,
                    style: StarsText.body.copyWith(color: StarsPalette.absent),
                  ),
                ),
              if (_assets == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (rows.isEmpty)
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.all(20),
                  gradient: StarsPalette.origamiSoft,
                  child: Column(
                    children: <Widget>[
                      const Icon(Icons.inventory_2_outlined, size: 30),
                      const SizedBox(height: 10),
                      Text(
                        query.isEmpty
                            ? 'Belum ada aset yang dipegang.'
                            : 'Tidak ada aset yang cocok.',
                        style: StarsText.body.copyWith(fontSize: 12.5),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ...grouped.entries.map(
                  (MapEntry<String, List<EmployeeAsset>> entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                entry.key.toUpperCase(),
                                style: StarsText.overline.copyWith(
                                  fontSize: 9.5,
                                  letterSpacing: 1.4,
                                  color: StarsPalette.inkMuted,
                                ),
                              ),
                            ),
                            Text(
                              '${entry.value.length} aset',
                              style: StarsText.label.copyWith(
                                fontSize: 10,
                                color: StarsPalette.inkFaint,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...entry.value.map(
                          (EmployeeAsset asset) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _AssetCard(asset: asset),
                          ),
                        ),
                      ],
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

class _Header extends StatelessWidget {
  const _Header({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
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
              Text('ASET SAYA', style: StarsText.overline),
              const SizedBox(height: 3),
              Text(
                'Inventaris di tangan',
                style: StarsText.display.copyWith(fontSize: 22),
              ),
            ],
          ),
        ),
        StatusBadge(
          label: '$count aset',
          color: StarsPalette.primary,
          dense: true,
        ),
      ],
    );
  }
}

class _AssetCard extends StatelessWidget {
  const _AssetCard({required this.asset});

  final EmployeeAsset asset;

  @override
  Widget build(BuildContext context) {
    final Color tone = switch (asset.condition) {
      'damaged' => StarsPalette.absent,
      'fair' => StarsPalette.late,
      _ => StarsPalette.present,
    };
    final String meta = <String?>[asset.serialNumber, asset.description]
        .whereType<String>()
        .where((String value) => value.trim().isNotEmpty)
        .join(' · ');
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: StarsPalette.border),
            ),
            child: const Icon(
              Icons.inventory_2_rounded,
              size: 17,
              color: StarsPalette.inkMuted,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(asset.name, style: StarsText.title.copyWith(fontSize: 13)),
                const SizedBox(height: 3),
                Text(
                  asset.code,
                  style: StarsText.mono.copyWith(
                    fontSize: 10,
                    color: StarsPalette.inkFaint,
                  ),
                ),
                if (meta.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.body.copyWith(fontSize: 11.5),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    StatusBadge(
                      label: asset.conditionLabel,
                      color: tone,
                      dense: true,
                    ),
                    if (asset.assignedAt != null)
                      StatusBadge(
                        label: 'Sejak ${_date(asset.assignedAt!)}',
                        color: StarsPalette.chromeMid,
                        dense: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _date(String value) {
    final DateTime? date = DateTime.tryParse(value);
    if (date == null) return value;
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
