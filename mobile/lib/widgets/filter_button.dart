import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Liste üstündeki filtre düğmesi.
class FilterButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool isSelected;

  /// Dokununca seçenekler mi açılır?
  final bool opensMenu;
  final VoidCallback onTap;

  const FilterButton({
    super.key,
    required this.label,
    this.icon,
    this.isSelected = false,
    this.opensMenu = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? context.scheme.onPrimary
        : context.scheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: isSelected ? context.scheme.primary : context.colors.sheet,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 0, opensMenu ? 8 : 14, 0),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: context.text.labelLarge?.copyWith(
                      fontSize: 13.5,
                      color: color,
                    ),
                  ),
                  if (opensMenu)
                    Icon(Icons.arrow_drop_down_rounded, color: color),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
