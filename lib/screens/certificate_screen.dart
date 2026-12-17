import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/app_identity.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

class CertificateScreen extends StatelessWidget {
  const CertificateScreen({super.key});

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
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('KEAMANAN', style: StarsText.overline),
                        SizedBox(height: 6),
                        Text('Sertifikat', style: StarsText.display),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _CertificateHero(),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Sidik jari'),
              _FingerprintCard(),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Detail sertifikat'),
              _DetailsCard(),
              const SizedBox(height: 18),
              const _VerificationCard(),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  'Sumber: deployment_cert.der · v${AppIdentity.version}',
                  style: StarsText.mono.copyWith(
                    fontSize: 10,
                    color: StarsPalette.inkFaint,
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

class _CertificateHero extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 22,
      padding: const EdgeInsets.all(20),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF7F9FE)],
      ),
      borderGradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Colors.white, Color(0xFFDCE7FF)],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const BrandMark(size: 54, glow: false),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      CertificateIdentity.displayName,
                      style: StarsText.headline.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sertifikat deployment Google Play',
                      style: StarsText.body.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const StatusBadge(
                label: 'Terverifikasi',
                color: StarsPalette.present,
                icon: Icons.verified_rounded,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Hairline(color: StarsPalette.borderStrong),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _HeroMetric(
                  label: 'KUNCI',
                  value: 'RSA',
                  caption: '2048-bit',
                ),
              ),
              Expanded(
                child: _HeroMetric(
                  label: 'TANDA TANGAN',
                  value: 'SHA-384',
                  caption: 'with RSA',
                ),
              ),
              Expanded(
                child: _HeroMetric(
                  label: 'PENERBIT',
                  value: 'Sendiri',
                  caption: 'self-signed',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: StarsText.overline.copyWith(fontSize: 8, letterSpacing: 1.2),
        ),
        const SizedBox(height: 7),
        Text(value, style: StarsText.title.copyWith(fontSize: 14)),
        const SizedBox(height: 2),
        Text(caption, style: StarsText.label.copyWith(fontSize: 10)),
      ],
    );
  }
}

class _FingerprintCard extends StatelessWidget {
  Future<void> _copy(BuildContext context, String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$label disalin.')));
  }

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: <Widget>[
          _FingerprintBlock(
            title: 'SHA-1',
            bytes: '20 byte · 160 bit',
            value: CertificateIdentity.sha1,
            onCopy: () =>
                _copy(context, 'Sidik jari SHA-1', CertificateIdentity.sha1),
          ),
          const SizedBox(height: 14),
          _FingerprintBlock(
            title: 'SHA-256',
            bytes: '32 byte · 256 bit',
            value: CertificateIdentity.sha256,
            onCopy: () => _copy(
              context,
              'Sidik jari SHA-256',
              CertificateIdentity.sha256,
            ),
          ),
        ],
      ),
    );
  }
}

class _FingerprintBlock extends StatelessWidget {
  const _FingerprintBlock({
    required this.title,
    required this.bytes,
    required this.value,
    required this.onCopy,
  });

  final String title;
  final String bytes;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: StarsPalette.surfaceSunken,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                title,
                style: StarsText.overline.copyWith(
                  fontSize: 9,
                  color: StarsPalette.silver,
                ),
              ),
              const SizedBox(width: 8),
              Text(bytes, style: StarsText.label.copyWith(fontSize: 9.5)),
              const Spacer(),
              GestureDetector(
                onTap: onCopy,
                behavior: HitTestBehavior.opaque,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.content_copy_rounded,
                      size: 12,
                      color: StarsPalette.inkFaint,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Salin',
                      style: StarsText.label.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            value,
            style: StarsText.mono.copyWith(fontSize: 11.5, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: Column(
        children: <Widget>[
          _DetailRow(label: 'Subjek', value: CertificateIdentity.subject),
          const Hairline(),
          _DetailRow(label: 'Penerbit', value: CertificateIdentity.issuer),
          const Hairline(),
          _DetailRow(
            label: 'Nomor seri',
            value: CertificateIdentity.serial,
            mono: true,
          ),
          const Hairline(),
          _DetailRow(
            label: 'Algoritma',
            value: CertificateIdentity.signatureAlgorithm,
            mono: true,
          ),
          const Hairline(),
          _DetailRow(
            label: 'Kunci publik',
            value: CertificateIdentity.keyAlgorithm,
            mono: true,
          ),
          const Hairline(),
          _DetailRow(label: 'Berlaku', value: CertificateIdentity.validFrom),
          const Hairline(),
          _DetailRow(
            label: 'Kedaluwarsa',
            value: CertificateIdentity.validUntil,
          ),
          const Hairline(),
          _DetailRow(
            label: 'Versi aplikasi',
            value: '${AppIdentity.version} (build ${AppIdentity.buildNumber})',
            mono: true,
          ),
          const Hairline(),
          const _DetailRow(
            label: 'Status',
            value: 'Valid · self-signed',
            highlight: true,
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
    this.mono = false,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool mono;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 86,
            child: Text(label, style: StarsText.label.copyWith(fontSize: 11.5)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: mono
                  ? StarsText.mono.copyWith(fontSize: 10.5, height: 1.5)
                  : StarsText.title.copyWith(
                      fontSize: 12,
                      height: 1.5,
                      color: highlight
                          ? StarsPalette.present
                          : StarsPalette.ink,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationCard extends StatelessWidget {
  const _VerificationCard();

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.terminal_rounded,
                size: 16,
                color: StarsPalette.inkMuted,
              ),
              const SizedBox(width: 9),
              Text(
                'Verifikasi berkas rilis',
                style: StarsText.title.copyWith(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Ini adalah sertifikat deployment Google Play App Signing. AAB '
            'diunggah memakai upload key, lalu Google Play menandatangani '
            'ulang APK yang didistribusikan dengan sertifikat ini.',
            style: StarsText.body.copyWith(fontSize: 11.5, height: 1.55),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: StarsPalette.border),
            ),
            child: SelectableText(
              r'apksigner verify --print-certs app-release.apk',
              style: StarsText.mono.copyWith(fontSize: 10.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
