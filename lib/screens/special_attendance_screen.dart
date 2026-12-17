import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Presensi khusus / dinas luar, adapted from the Stitch "Presensi Khusus &
/// Dinas" screen. Values are illustrative because the app has no live GPS/HR
/// backend yet.
class SpecialAttendanceScreen extends StatefulWidget {
  const SpecialAttendanceScreen({super.key});

  @override
  State<SpecialAttendanceScreen> createState() =>
      _SpecialAttendanceScreenState();
}

class _SpecialAttendanceScreenState extends State<SpecialAttendanceScreen> {
  final TextEditingController _reason = TextEditingController();
  int _type = 0;

  static const List<(IconData, String, String)> _types =
      <(IconData, String, String)>[
        (Icons.local_shipping_rounded, 'Dinas Luar / Antar Hub', 'Umum'),
        (Icons.contact_page_rounded, 'Kunjungan Klien / Mitra', 'Eksternal'),
        (Icons.signal_cellular_alt_rounded, 'Kendala Geofence / GPS', 'Teknis'),
        (Icons.report_problem_rounded, 'Penugasan Darurat', 'Prioritas'),
      ];

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String className = AppScope.of(context).classFilter;

    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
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
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('PRESENSI', style: StarsText.overline),
                        SizedBox(height: 5),
                        Text(
                          'Presensi Khusus & Dinas',
                          style: StarsText.display,
                        ),
                      ],
                    ),
                  ),
                  StudentAvatar(initials: 'RR', size: 40),
                ],
              ),
              const SizedBox(height: 14),
              _StatusStrip(),
              const SizedBox(height: 12),
              _LocationWarning(className: className),
              const SizedBox(height: 20),
              SectionHeader(
                title: 'Jenis penugasan',
                eyebrow: 'Wajib dipilih',
                trailing: Text(
                  '1 pilihan',
                  style: StarsText.label.copyWith(
                    fontSize: 10,
                    color: StarsPalette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (int i = 0; i < _types.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _TypeTile(
                    icon: _types[i].$1,
                    title: _types[i].$2,
                    badge: _types[i].$3,
                    selected: _type == i,
                    onTap: () => setState(() => _type = i),
                  ),
                ),
              const SizedBox(height: 14),
              const SectionHeader(
                title: 'Detail otorisasi & lokasi',
                eyebrow: 'Auto-fill',
              ),
              _DetailCard(className: className),
              const SizedBox(height: 14),
              const SectionHeader(
                title: 'Bukti dokumen / foto lokasi',
                eyebrow: 'Terenkripsi EXIF',
              ),
              const _ProofCard(),
              const SizedBox(height: 14),
              const SectionHeader(
                title: 'Alasan penugasan khusus',
                eyebrow: 'Opsional',
              ),
              StarsCard(
                radius: 16,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: TextField(
                  controller: _reason,
                  maxLines: 4,
                  maxLength: 250,
                  style: StarsText.body.copyWith(
                    fontSize: 12.5,
                    color: StarsPalette.ink,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText:
                        'Jelaskan singkat alasan presensi di luar radius...',
                    hintStyle: StarsText.body.copyWith(
                      fontSize: 12,
                      color: StarsPalette.inkFaint,
                    ),
                    counterStyle: StarsText.label.copyWith(
                      fontSize: 9.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.verified_user_rounded,
                      size: 15,
                      color: StarsPalette.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pengajuan diverifikasi oleh supervisor dan tercatat '
                        'pada audit perusahaan.',
                        style: StarsText.label.copyWith(
                          fontSize: 10,
                          height: 1.5,
                          color: StarsPalette.primaryDeep,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => _submit(context),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: const Text('Kirim pengajuan presensi khusus'),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 15),
                  label: const Text('Batal'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Pengajuan presensi khusus terkirim untuk verifikasi.'),
        ),
      );
  }
}

class _StatusStrip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.shield_rounded,
            size: 14,
            color: StarsPalette.primary,
          ),
          const SizedBox(width: 6),
          Text(
            'Portal Perusahaan v4.2',
            style: StarsText.label.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: StarsPalette.primary,
            ),
          ),
          const Spacer(),
          const Icon(
            Icons.check_circle_rounded,
            size: 13,
            color: StarsPalette.present,
          ),
          const SizedBox(width: 5),
          Text(
            'Verifikasi otomatis terhubung',
            style: StarsText.label.copyWith(
              fontSize: 9.5,
              color: StarsPalette.present,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationWarning extends StatelessWidget {
  const _LocationWarning({required this.className});

  final String className;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE9E9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.location_off_rounded,
                  size: 18,
                  color: StarsPalette.absent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Presensi luar radius terdeteksi',
                      style: StarsText.title.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Deviasi geofence +340 m dari titik absen',
                      style: StarsText.label.copyWith(
                        fontSize: 10,
                        color: StarsPalette.absent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.near_me_rounded,
                      size: 13,
                      color: StarsPalette.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Posisi GPS saat ini · $className',
                      style: StarsText.label.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  'Jl. Raya Bekasi KM.27, Jakarta Timur',
                  style: StarsText.label.copyWith(fontSize: 10),
                ),
                const SizedBox(height: 9),
                Row(
                  children: <Widget>[
                    _Meta(label: 'NTP SYNC WIB', value: '07:33:24'),
                    const SizedBox(width: 24),
                    _Meta(label: 'AKURASI', value: '±3,2 m'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: StarsText.overline.copyWith(fontSize: 7.5, letterSpacing: 1),
        ),
        const SizedBox(height: 3),
        Text(value, style: StarsText.numeric.copyWith(fontSize: 13)),
      ],
    );
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.icon,
    required this.title,
    required this.badge,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      color: selected ? const Color(0xFFEDF4FF) : null,
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: selected ? Colors.white : StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 18,
              color: selected ? StarsPalette.primary : StarsPalette.inkMuted,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.title.copyWith(fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F1FF),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge,
                    style: StarsText.label.copyWith(
                      fontSize: 8.5,
                      color: StarsPalette.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            selected
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 18,
            color: selected ? StarsPalette.primary : StarsPalette.borderStrong,
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({required this.className});

  final String className;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: <Widget>[
          _DetailRow(
            label: 'No. Surat Perintah Kerja / Tugas',
            value: 'DS/2026/X/08492',
            icon: Icons.tag_rounded,
            trailing: const StatusBadge(
              label: 'Valid',
              color: StarsPalette.present,
              dense: true,
            ),
          ),
          const SizedBox(height: 12),
          _DetailRow(
            label: 'Titik lokasi tugas / destinasi',
            value: 'Lingkungan kerja · $className',
            icon: Icons.location_on_rounded,
          ),
          const SizedBox(height: 12),
          _DetailRow(
            label: 'Supervisor penanggung jawab',
            value: 'Raihan Rivana · Atasan langsung',
            icon: Icons.person_rounded,
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.icon,
    this.trailing,
  });

  final String label;
  final String value;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: StarsText.label.copyWith(
            fontSize: 10,
            color: StarsPalette.inkFaint,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: StarsPalette.surfaceSunken,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 14, color: StarsPalette.primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.label.copyWith(
                    fontSize: 11,
                    color: StarsPalette.ink,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ],
    );
  }
}

class _ProofCard extends StatelessWidget {
  const _ProofCard();

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F1FF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.image_rounded,
                  color: StarsPalette.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Surat_Tugas_Ekspedisi.jpg',
                      style: StarsText.title.copyWith(fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '1,8 MB · Baru saja',
                      style: StarsText.label.copyWith(fontSize: 9.5),
                    ),
                    const SizedBox(height: 5),
                    const StatusBadge(
                      label: 'Metadata GPS valid',
                      color: StarsPalette.present,
                      dense: true,
                      icon: Icons.verified_rounded,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.close_rounded,
                size: 16,
                color: StarsPalette.inkFaint,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.photo_camera_rounded, size: 15),
                  label: const Text('Foto ulang'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.folder_open_rounded, size: 15),
                  label: const Text('Pilih berkas'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
