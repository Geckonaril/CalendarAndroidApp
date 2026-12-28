import 'package:flutter/material.dart';

import '../models/event_category.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';

/// Kategori listesindeki satır. [onEdit] ve [onDelete] verilmezse
/// kategori yalnızca gösterilir.
class CategoryTile extends StatelessWidget {
  final EventCategory category;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const CategoryTile({
    super.key,
    required this.category,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.toneOf(category.colorHex);

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      onTap: onEdit,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: tone.container,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          categoryIcon(category.iconKey),
          size: 21,
          color: tone.accent,
        ),
      ),
      title: Text(category.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: category.eventCount == 0
          ? null
          : Text('${category.eventCount} etkinlik'),
      trailing: onDelete == null
          ? null
          : IconButton(
              tooltip: 'Sil',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded, size: 22),
            ),
    );
  }
}
