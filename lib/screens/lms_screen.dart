import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Menu LMS (pembelajaran) — masih placeholder.
///
/// Materi pelatihan belum diisi, jadi layar ini menjelaskan bahwa konten
/// menunggu atasan/HRD. Bila nanti LMS aktif, daftar video diambil dari
/// endpoint `/lms/*` yang sama dengan dashboard web.
class LmsScreen extends StatelessWidget {
  const LmsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text('PEMBELAJARAN', style: StarsText.overline),
                        const SizedBox(height: 6),
                        Text(
                          'LMS',
                          style: StarsText.display.copyWith(fontSize: 26),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              StarsCard(
                radius: 18,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: StarsPalette.secondary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.play_circle_outline_rounded,
                        size: 22,
                        color: StarsPalette.secondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Belum ada materi pembelajaran',
                      style: StarsText.title.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Atasan kamu belum memberikan informasi terkait '
                      'pembelajaranmu. Materi pelatihan akan tampil di sini '
                      'setelah atasan atau HRD menambahkannya.',
                      style: StarsText.body.copyWith(
                        fontSize: 12,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Video onboarding yang sudah diberikan HRD tetap bisa diputar '
                'dari menu Onboarding.',
                style: StarsText.label.copyWith(
                  fontSize: 10.5,
                  height: 1.5,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
