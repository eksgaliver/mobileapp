import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/theme.dart';

/// Penanda bahwa layar memakai data tersimpan karena server tidak terjangkau.
class CachedDataNotice extends StatelessWidget {
  const CachedDataNotice({
    super.key,
    required this.savedAt,
    this.label = 'Data tersimpan',
  });

  final DateTime savedAt;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Icon(Icons.history_rounded, size: 14, color: StarsPalette.late),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '$label · ${formatClockWib(savedAt)} WIB — menunggu sinyal '
            'untuk memperbarui.',
            style: StarsText.label.copyWith(
              fontSize: 10.5,
              color: StarsPalette.late,
            ),
          ),
        ),
      ],
    );
  }
}
