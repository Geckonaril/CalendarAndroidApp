import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/event_category.dart';
import '../../services/admin_service.dart';
import '../../services/api_client.dart';
import '../../state/calendar_store.dart';
import '../../theme/app_colors.dart';
import '../../utils/layout.dart';
import '../../widgets/category_form.dart';
import '../../widgets/category_tile.dart';
import '../../widgets/common.dart';

/// Tüm kullanıcıların gördüğü hazır kategorilerin yönetimi.
class AdminCategoriesScreen extends StatefulWidget {
  const AdminCategoriesScreen({super.key});

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  late final AdminService _admin = AppScope.of(context).admin;
  late final CalendarStore _store = AppScope.of(context).store;

  List<EventCategory>? _categories;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final categories = await _admin.categories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _error = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  /// Yöneticinin kendi takvimi de aynı kategorileri kullanır.
  Future<void> _reload() async {
    await _load();
    await _store.refreshCatalog();
    await _store.refresh();
  }

  Future<void> _edit([EventCategory? category]) async {
    final saved = await showCategoryForm(
      context,
      category: category,
      save: _admin.saveCategory,
    );
    if (saved != null) await _reload();
  }

  Future<void> _delete(EventCategory category) async {
    final confirmed = await confirm(
      context,
      title: '“${category.name}” herkesten silinsin mi?',
      message: category.eventCount == 0
          ? 'Bu kategoriyi kullanan etkinlik yok.'
          : 'Kullanıcıların bu kategorideki ${category.eventCount} etkinliği '
                'silinmez, yalnızca kategorisiz kalır.',
      action: 'Sil',
    );
    if (!confirmed || !mounted) return;

    final isDeleted = await runWithErrorMessage(
      context,
      () => _admin.deleteCategory(category.id),
    );
    if (!isDeleted || !mounted) return;

    showMessage(context, '“${category.name}” silindi');
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories;

    return Scaffold(
      appBar: AppBar(title: const Text('Hazır kategoriler')),
      floatingActionButton: categories == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _edit,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Yeni kategori'),
            ),
      body: categories == null
          ? Center(
              child: switch (_error) {
                final error? => LoadError(message: error, onRetry: _load),
                null => const CircularProgressIndicator(),
              },
            )
          : ListView(
              padding: context.pagePadding(top: 4, bottom: 100),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
                  child: Text(
                    'Buradaki değişiklikler tüm kullanıcılara yansır.',
                    style: context.text.bodyMedium?.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                ),
                GroupCard(
                  dividerIndent: 72,
                  children: [
                    for (final category in categories)
                      CategoryTile(
                        category: category,
                        onEdit: () => _edit(category),
                        onDelete: () => _delete(category),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
