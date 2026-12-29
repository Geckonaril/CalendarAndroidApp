import 'package:flutter/material.dart';

import '../state/view_controller.dart';
import '../theme/app_colors.dart';
import '../utils/layout.dart';

/// Geniş ekranlarda alt çubuğun yerine geçen yan çubuk.
class HomeSideRail extends StatelessWidget {
  final CalendarViewType selected;
  final ValueChanged<CalendarViewType> onSelected;
  final VoidCallback onCreate;

  const HomeSideRail({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 80,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            FloatingActionButton(
              heroTag: null,
              tooltip: 'Yeni etkinlik',
              onPressed: onCreate,
              child: const Icon(Icons.add_rounded, size: 28),
            ),
            SizedBox(height: context.isShort ? 6 : 20),
            for (final type in CalendarViewType.values)
              _RailButton(
                type: type,
                isSelected: type == selected,
                // Yükseklik azsa yalnızca simge gösterilir.
                showLabel: !context.isShort,
                onTap: () => onSelected(type),
              ),
          ],
        ),
      ),
    ),
  );
}

class _RailButton extends StatelessWidget {
  final CalendarViewType type;
  final bool isSelected;
  final bool showLabel;
  final VoidCallback onTap;

  const _RailButton({
    required this.type,
    required this.isSelected,
    required this.showLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? context.scheme.onPrimaryContainer
        : context.colors.muted;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${type.label} görünümü',
      excludeSemantics: true,
      child: Tooltip(
        message: type.label,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: showLabel ? 3 : 0),
          child: Material(
            color: isSelected
                ? context.scheme.primaryContainer
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: 64,
                height: showLabel ? 58 : 44,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(type.icon, size: 22, color: color),
                    if (showLabel) ...[
                      const SizedBox(height: 3),
                      Text(
                        type.label,
                        maxLines: 1,
                        style: context.text.labelMedium?.copyWith(color: color),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
