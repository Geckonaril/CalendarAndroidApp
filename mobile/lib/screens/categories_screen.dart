import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/event_category.dart';
import '../state/calendar_store.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';
import '../widgets/category_form.dart';
import '../widgets/common.dart';

/// Kategori yönetimi: hazır kategoriler ve kullanıcının kendi kategorileri.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  late final CalendarStore _store = AppScope.of(context).store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _store.refreshCatalog(),
    );
  }

  Future<void> _delete(EventCategory category) async {
    final confirmed = await confirm(
      context,
      title: '“${category.name}” silinsin mi?',
      message: category.eventCount == 0
          ? 'Bu kategoriyi kullanan etkinlik yok.'
          : 'Bu kategorideki ${category.eventCount} etkinlik silinmez, '
                'yalnızca kategorisiz kalır.',
      action: 'Sil',
    );
    if (!confirmed || !mounted) return;

    final deleted = await runWithErrorMessage(
      context,
      () => _store.deleteCategory(category),
    );
    if (deleted && mounted) {
      showMessage(context, '“${category.name}” silindi');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kategoriler')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCategoryForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Yeni kategori'),
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final own = _store.categories.where((c) => !c.isSystem).toList();
          final system = _store.categories.where((c) => c.isSystem).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            children: [
              const SectionLabel(
                'Kategorilerim',
                padding: EdgeInsets.fromLTRB(8, 12, 8, 8),
              ),
              if (own.isEmpty)
                const Card(
                  child: SizedBox(
                    width: double.infinity,
                    child: EmptyState(
                      icon: Icons.sell_outlined,
                      title: 'Henüz kendi kategorin yok',
                      message:
                          'Etkinliklerini renk ve simgeyle gruplamak için '
                          'yeni bir kategori ekle.',
                    ),
                  ),
                )
              else
                GroupCard(
                  dividerIndent: 72,
                  children: [
                    for (final category in own)
                      _CategoryRow(
                        category: category,
                        onEdit: () =>
                            showCategoryForm(context, category: category),
                        onDelete: () => _delete(category),
                      ),
                  ],
                ),
              const SectionLabel(
                'Hazır kategoriler',
                padding: EdgeInsets.fromLTRB(8, 24, 8, 8),
              ),
              GroupCard(
                dividerIndent: 72,
                children: [
                  for (final category in system)
                    _CategoryRow(category: category),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final EventCategory category;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _CategoryRow({required this.category, this.onEdit, this.onDelete});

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
