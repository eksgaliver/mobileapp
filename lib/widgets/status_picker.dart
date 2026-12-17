import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';

/// Four-way attendance control used on the attendance sheet and student detail.
class StatusPicker extends StatelessWidget {
  const StatusPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.height = 36,
  });

  final AttendanceStatus? value;
  final ValueChanged<AttendanceStatus> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (int i = 0; i < AttendanceStatus.values.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _StatusOption(
              status: AttendanceStatus.values[i],
              selected: value == AttendanceStatus.values[i],
              height: height,
              onTap: () => onChanged(AttendanceStatus.values[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusOption extends StatelessWidget {
  const _StatusOption({
    required this.status,
    required this.selected,
    required this.height,
    required this.onTap,
  });

  final AttendanceStatus status;
  final bool selected;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: height,
      decoration: BoxDecoration(
        color: selected
            ? status.color.withValues(alpha: 0.16)
            : StarsPalette.surfaceSunken,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: selected
              ? status.color.withValues(alpha: 0.55)
              : StarsPalette.border,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          splashColor: status.color.withValues(alpha: 0.12),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  status.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: 0.1,
                    color: selected ? status.color : StarsPalette.inkFaint,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal, scrollable class selector shared by two tabs.
class ClassSelector extends StatelessWidget {
  const ClassSelector({
    super.key,
    required this.classes,
    required this.selected,
    required this.onChanged,
  });

  final List<String> classes;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: classes.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final String item = classes[index];
          final bool active = item == selected;
          return GestureDetector(
            onTap: () => onChanged(item),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? StarsPalette.silver : StarsPalette.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: active ? Colors.white : StarsPalette.border,
                ),
              ),
              child: Text(
                item,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: active ? Colors.white : StarsPalette.inkMuted,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
