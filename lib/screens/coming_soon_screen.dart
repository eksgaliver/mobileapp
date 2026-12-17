import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Placeholder untuk modul yang belum final (KPI).
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({
    super.key,
    required this.title,
    required this.eyebrow,
    this.description =
        'Modul ini sedang disiapkan. Data akan muncul otomatis setelah '
        'penilaian dan targetnya difinalkan HRD.',
  });

  final String title;
  final String eyebrow;
  final String description;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 132),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: <Widget>[
          Text(eyebrow.toUpperCase(), style: StarsText.overline),
          const SizedBox(height: 7),
          Text(title, style: StarsText.display),
          const SizedBox(height: 22),
          StarsCard(
            radius: 22,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: StarsPalette.late.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Coming soon',
                    style: StarsText.label.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: StarsPalette.late,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Belum dirilis',
                  style: StarsText.headline.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: StarsText.body.copyWith(fontSize: 12.5, height: 1.55),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
