import 'package:flutter/material.dart';

import '../state/view_controller.dart';
import '../theme/app_colors.dart';

/// Altta yüzen görünüm çubuğu ve yeni etkinlik düğmesi.
class HomeBottomBar extends StatelessWidget {
  static const _height = 60.0;

  final CalendarViewType selected;
  final ValueChanged<CalendarViewType> onSelected;
  final VoidCallback onCreate;

  const HomeBottomBar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Container(
                height: _height,
                constraints: const BoxConstraints(maxWidth: 380),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: context.colors.sheet,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: context.colors.line),
                  boxShadow: [
                    BoxShadow(
                      color: context.colors.shadow,
                      blurRadius: 22,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    for (final type in CalendarViewType.values)
                      _ViewButton(
                        type: type,
                        isSelected: type == selected,
                        onTap: () => onSelected(type),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox.square(
              dimension: _height,
              child: FloatingActionButton(
                heroTag: null,
                tooltip: 'Yeni etkinlik',
                onPressed: onCreate,
                child: const Icon(Icons.add_rounded, size: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Seçili görünümün adı da yazılır; diğerleri yalnızca simgedir.
class _ViewButton extends StatelessWidget {
  static const _duration = Duration(milliseconds: 240);

  final CalendarViewType type;
  final bool isSelected;
  final VoidCallback onTap;

  const _ViewButton({
    required this.type,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? context.scheme.onPrimaryContainer
        : context.colors.muted;

    return TweenAnimationBuilder<double>(
      tween: Tween(end: isSelected ? 1 : 0),
      duration: _duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Expanded(
        // Seçili düğme, yazısına yer açmak için genişler.
        flex: (100 + 95 * t).round(),
        child: Semantics(
          button: true,
          selected: isSelected,
          label: '${type.label} görünümü',
          excludeSemantics: true,
          child: Tooltip(
            message: type.label,
            child: Material(
              color: Color.lerp(
                context.scheme.primaryContainer.withValues(alpha: 0),
                context.scheme.primaryContainer,
                t,
              ),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: SizedBox.expand(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(type.icon, size: 22, color: color),
                      if (t > 0)
                        Flexible(
                          child: ClipRect(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              widthFactor: t,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text(
                                  type.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.fade,
                                  style: context.text.labelLarge?.copyWith(
                                    color: color.withValues(alpha: t),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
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
