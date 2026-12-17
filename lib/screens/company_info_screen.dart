import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/company_info.dart';
import '../core/connectivity_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/profile_avatar.dart';

/// Halaman Perusahaan supir: pool, koordinator, kepala wilayah, pimpinan
/// (CEO, chief marketing/relation/internal, PIC KPI), dan target KM.
class CompanyInfoScreen extends StatefulWidget {
  const CompanyInfoScreen({super.key});

  @override
  State<CompanyInfoScreen> createState() => _CompanyInfoScreenState();
}

class _CompanyInfoScreenState extends State<CompanyInfoScreen>
    with ConnectionRecovery<CompanyInfoScreen> {
  CompanyInfo? _info;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: profil perusahaan dimuat ulang otomatis.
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
      final CompanyInfo info = await fetchCompanyInfo();
      if (!mounted) return;
      setState(() {
        _info = info;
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
        _error = 'Informasi tidak dapat dimuat: $error';
      });
    }
  }

  Future<void> _openMaps({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    final String geo =
        'geo:$latitude,$longitude'
        '?q=$latitude,$longitude(${Uri.encodeComponent(label)})';
    try {
      await AndroidIntent(action: 'action_view', data: geo).launch();
      return;
    } catch (_) {
      // Lanjut ke tautan universal bila tidak ada handler `geo:`.
    }
    try {
      await AndroidIntent(
        action: 'action_view',
        data:
            'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude',
      ).launch();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tidak bisa membuka Maps: $error')),
      );
    }
  }

  static String _thousands(double value) {
    final String text = value.round().toString();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write('.');
      buffer.write(text[i]);
    }
    return buffer.toString();
  }

  static String _meters(double? value) {
    if (value == null) return '—';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)} km';
    return '${value.round()} m';
  }

  @override
  Widget build(BuildContext context) {
    final CompanyInfo? info = _info;
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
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
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('PERUSAHAAN', style: StarsText.overline),
                        SizedBox(height: 6),
                        Text('Mengenal perusahaan', style: StarsText.display),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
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
                        'Informasi tidak dapat dimuat',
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
              else if (info != null) ...<Widget>[
                _CompanyCard(info: info),
                const SizedBox(height: 12),
                _PoolCard(info: info, onOpenMaps: _openMaps),
                const SizedBox(height: 12),
                _PersonCard(
                  title: 'Koordinator lapangan',
                  icon: Icons.supervisor_account_rounded,
                  person: info.coordinator,
                  empty: 'Belum ada koordinator untuk unit ini.',
                ),
                const SizedBox(height: 12),
                _PersonCard(
                  title: 'Kepala wilayah',
                  icon: Icons.terrain_rounded,
                  person: info.regionalHead,
                  empty: 'Kepala wilayah belum ditetapkan.',
                ),
                const SizedBox(height: 12),
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.account_balance_rounded,
                            size: 16,
                            color: StarsPalette.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Pemegang posisi penting di perusahaan',
                              style: StarsText.title.copyWith(fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Hairline(),
                      _PersonRow(person: info.ceo, fallback: 'CEO'),
                      const Hairline(),
                      _PersonRow(
                        person: info.chiefMarketing,
                        fallback: 'Chief Marketing belum ditetapkan.',
                      ),
                      const Hairline(),
                      _PersonRow(
                        person: info.chiefRelation,
                        fallback: 'Chief Relation belum ditetapkan.',
                      ),
                      const Hairline(),
                      _PersonRow(
                        person: info.chiefInternal,
                        fallback: 'Chief Internal belum ditetapkan.',
                      ),
                      const Hairline(),
                      _PersonRow(
                        person: info.kpi,
                        fallback: 'PIC KPI belum ditetapkan.',
                      ),
                      const Hairline(),
                      _PersonRow(
                        person: info.regionalHeadW1,
                        fallback: 'Kepala wilayah W1 belum ditetapkan.',
                        role: 'Kepala wilayah W1',
                      ),
                      const Hairline(),
                      _PersonRow(
                        person: info.regionalHeadW3,
                        fallback: 'Kepala wilayah W3 belum ditetapkan.',
                        role: 'Kepala wilayah W3',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _KmCard(km: info.km),
                const SizedBox(height: 14),
                Text(
                  'Data mengikuti master HRD & operasional. Hubungi koordinator '
                  'atau HRD bila ada yang perlu diperbarui.',
                  style: StarsText.label.copyWith(
                    fontSize: 10.5,
                    height: 1.5,
                    color: StarsPalette.inkFaint,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompanyCard extends StatelessWidget {
  const _CompanyCard({required this.info});

  final CompanyInfo info;

  @override
  Widget build(BuildContext context) {
    final String initials = info.companyName.isEmpty
        ? 'ST'
        : info.companyName
              .split(RegExp(r'\s+'))
              .where((String part) => part.isNotEmpty)
              .take(2)
              .map((String part) => part[0].toUpperCase())
              .join();
    return StarsCard(
      radius: 22,
      padding: const EdgeInsets.all(18),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF7F9FE)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: StarsPalette.borderStrong),
                ),
                child: Text(
                  initials,
                  style: StarsText.headline.copyWith(
                    fontSize: 18,
                    color: StarsPalette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      info.companyName.isEmpty
                          ? 'Perusahaan'
                          : info.companyName,
                      style: StarsText.headline.copyWith(fontSize: 18),
                    ),
                    if ((info.companyLegalName ?? '').trim().isNotEmpty &&
                        info.companyLegalName != info.companyName) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        info.companyLegalName!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: StarsText.body.copyWith(
                          fontSize: 11,
                          color: StarsPalette.inkMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      info.companyCode.isEmpty ? '—' : info.companyCode,
                      style: StarsText.mono.copyWith(
                        fontSize: 10.5,
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              StatusBadge(
                label: info.employeeName.isEmpty ? 'Supir' : info.employeeName,
                color: StarsPalette.primary,
                dense: true,
              ),
              if (info.employeeRegion != null)
                StatusBadge(
                  label: info.employeeRegion!,
                  color: StarsPalette.present,
                  dense: true,
                ),
              if (info.unitPlate != null)
                StatusBadge(
                  label: 'Unit ${info.unitPlate}',
                  color: StarsPalette.inkMuted,
                  dense: true,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PoolCard extends StatelessWidget {
  const _PoolCard({required this.info, required this.onOpenMaps});

  final CompanyInfo info;
  final Future<void> Function({
    required double latitude,
    required double longitude,
    required String label,
  })
  onOpenMaps;

  @override
  Widget build(BuildContext context) {
    final List<InfoPool> pools = info.pools;
    final List<InfoPool> mapped = pools
        .where((InfoPool pool) => pool.hasCoordinates)
        .toList();
    if (pools.isEmpty) {
      return StarsCard(
        radius: 18,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            const Icon(
              Icons.local_shipping_rounded,
              size: 18,
              color: StarsPalette.inkMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Pool belum ditetapkan untuk shift Anda. Hubungi HRD/koordinator.',
                style: StarsText.body.copyWith(fontSize: 12, height: 1.5),
              ),
            ),
          ],
        ),
      );
    }

    return StarsCard(
      radius: 18,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.local_shipping_rounded,
                  size: 16,
                  color: StarsPalette.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Pool & titik absensi',
                  style: StarsText.title.copyWith(fontSize: 12.5),
                ),
                const Spacer(),
                StatusBadge(
                  label: '${pools.length} titik',
                  color: StarsPalette.primary,
                  dense: true,
                ),
              ],
            ),
          ),
          if (mapped.isNotEmpty)
            SizedBox(
              height: 180,
              child: IgnorePointer(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(
                      mapped.first.latitude!,
                      mapped.first.longitude!,
                    ),
                    initialZoom: 12,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                  ),
                  children: <Widget>[
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.stars.raihanrivana',
                    ),
                    MarkerLayer(
                      markers: <Marker>[
                        for (final InfoPool pool in mapped)
                          Marker(
                            point: LatLng(pool.latitude!, pool.longitude!),
                            width: 32,
                            height: 32,
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: StarsPalette.primary,
                              size: 30,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          for (final InfoPool pool in pools)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.pin_drop_outlined,
                    size: 16,
                    color: StarsPalette.inkMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          pool.name,
                          style: StarsText.title.copyWith(fontSize: 12),
                        ),
                        Text(
                          '${pool.region ?? '—'} · radius ${_CompanyInfoScreenState._meters(pool.radiusMeters)}',
                          style: StarsText.label.copyWith(
                            fontSize: 9.5,
                            color: StarsPalette.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pool.hasCoordinates)
                    TextButton(
                      onPressed: () => onOpenMaps(
                        latitude: pool.latitude!,
                        longitude: pool.longitude!,
                        label: pool.name,
                      ),
                      child: const Text('Maps'),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.title,
    required this.icon,
    required this.person,
    required this.empty,
  });

  final String title;
  final IconData icon;
  final InfoPerson? person;
  final String empty;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 16, color: StarsPalette.primary),
              const SizedBox(width: 8),
              Text(title, style: StarsText.title.copyWith(fontSize: 12.5)),
            ],
          ),
          const SizedBox(height: 4),
          const Hairline(),
          _PersonRow(person: person, fallback: empty),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.fallback, this.role});

  final InfoPerson? person;
  final String fallback;

  /// Label jabatan pengganti, mis. "Kepala wilayah W1".
  final String? role;

  @override
  Widget build(BuildContext context) {
    final InfoPerson? data = person;
    if (data == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          fallback,
          style: StarsText.body.copyWith(
            fontSize: 11.5,
            color: StarsPalette.inkFaint,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          ProfileAvatar(
            initials: data.initials,
            photoKey: data.photo,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  data.name,
                  style: StarsText.title.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  role ?? data.position ?? '—',
                  style: StarsText.label.copyWith(
                    fontSize: 10,
                    color: StarsPalette.inkMuted,
                  ),
                ),
                if ((data.phone ?? '').isNotEmpty)
                  Text(
                    data.phone!,
                    style: StarsText.mono.copyWith(
                      fontSize: 9.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KmCard extends StatelessWidget {
  const _KmCard({required this.km});

  final InfoKm km;

  static Widget _tier(String label, double threshold, String activeTier) {
    final bool active = activeTier == label.toLowerCase();
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? StarsPalette.primary.withValues(alpha: 0.12)
              : StarsPalette.surfaceSunken,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? StarsPalette.primary : StarsPalette.border,
          ),
        ),
        child: Column(
          children: <Widget>[
            Icon(
              Icons.military_tech_rounded,
              size: 16,
              color: active ? StarsPalette.primary : StarsPalette.inkFaint,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: StarsText.label.copyWith(
                fontSize: 9,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active
                    ? StarsPalette.primaryDeep
                    : StarsPalette.inkMuted,
              ),
            ),
            Text(
              '≥ ${_CompanyInfoScreenState._thousands(threshold)} km',
              style: StarsText.label.copyWith(
                fontSize: 8,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.speed_rounded,
                size: 16,
                color: StarsPalette.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Target KM bulan ini',
                style: StarsText.title.copyWith(fontSize: 12.5),
              ),
              const Spacer(),
              StatusBadge(
                label: km.tier.toUpperCase(),
                color: km.tier == 'gold'
                    ? const Color(0xFF9A6700)
                    : km.tier == 'silver'
                    ? const Color(0xFF51607A)
                    : const Color(0xFF9A4E1E),
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${_CompanyInfoScreenState._thousands(km.kmMonth)} km',
                style: StarsText.display.copyWith(fontSize: 26),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'dari target ${_CompanyInfoScreenState._thousands(km.targetKm)} km',
                  style: StarsText.body.copyWith(
                    fontSize: 11,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: km.progress,
              minHeight: 7,
              backgroundColor: StarsPalette.surfaceSunken,
              valueColor: const AlwaysStoppedAnimation<Color>(
                StarsPalette.primary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${km.tripsMonth} trip · ${km.region ?? 'wilayah'} · target '
            '${km.targetSource == 'unit' ? 'unit (ditetapkan admin)' : 'aturan wilayah'}',
            style: StarsText.label.copyWith(
              fontSize: 9.5,
              color: StarsPalette.inkFaint,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _tier('Bronze', 0, km.tier),
              const SizedBox(width: 8),
              _tier('Silver', km.silverKm, km.tier),
              const SizedBox(width: 8),
              _tier('Gold', km.goldKm, km.tier),
            ],
          ),
        ],
      ),
    );
  }
}
