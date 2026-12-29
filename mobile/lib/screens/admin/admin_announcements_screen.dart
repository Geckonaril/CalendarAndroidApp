import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/announcement.dart';
import '../../services/admin_service.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../utils/dates.dart';
import '../../utils/layout.dart';
import '../../widgets/announcement_form.dart';
import '../../widgets/common.dart';
import '../../widgets/user_avatar.dart';

/// Duyuruları yayınlama, düzenleme ve silme.
class AdminAnnouncementsScreen extends StatefulWidget {
  const AdminAnnouncementsScreen({super.key});

  @override
  State<AdminAnnouncementsScreen> createState() =>
      _AdminAnnouncementsScreenState();
}

class _AdminAnnouncementsScreenState extends State<AdminAnnouncementsScreen> {
  late final AdminService _admin = AppScope.of(context).admin;

  List<Announcement>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _admin.announcements();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _reload() async {
    final announcements = AppScope.of(context).announcements;
    await _load();
    await announcements.load();
  }

  Future<void> _edit([Announcement? item]) async {
    final isSaved = await showAnnouncementForm(context, announcement: item);
    if (!isSaved || !mounted) return;

    showMessage(
      context,
      item == null ? 'Duyuru yayınlandı' : 'Duyuru güncellendi',
    );
    await _reload();
  }

  Future<void> _delete(Announcement item) async {
    final confirmed = await confirm(
      context,
      title: '“${item.title}” silinsin mi?',
      message: 'Duyuru kullanıcıların ekranından kalkar.',
      action: 'Sil',
    );
    if (!confirmed || !mounted) return;

    final isDeleted = await runWithErrorMessage(
      context,
      () => _admin.deleteAnnouncement(item.id),
    );
    if (isDeleted && mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;

    return Scaffold(
      appBar: AppBar(title: const Text('Duyurular')),
      floatingActionButton: items == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _edit,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Yeni duyuru'),
            ),
      body: items == null || items.isEmpty
          ? Center(
              child: switch ((items, _error)) {
                (null, final error?) => LoadError(
                  message: error,
                  onRetry: _load,
                ),
                (null, null) => const CircularProgressIndicator(),
                _ => const EmptyState(
                  icon: Icons.campaign_outlined,
                  title: 'Henüz duyuru yok',
                  message:
                      'Yayınladığın duyuru tüm kullanıcıların '
                      'takviminin üstünde görünür.',
                ),
              },
            )
          : ListView(
              padding: context.pagePadding(top: 8, bottom: 100),
              children: [
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AnnouncementCard(
                      item: item,
                      onEdit: () => _edit(item),
                      onDelete: () => _delete(item),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Announcement item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AnnouncementCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  String get _period {
    final start = Dates.medium(item.createdAt);
    final end = item.expiresAt;
    return end == null ? '$start · süresiz' : '$start – ${Dates.medium(end)}';
  }

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  item.isActive
                      ? const StatusBadge('Yayında')
                      : StatusBadge(
                          'Süresi doldu',
                          color: context.colors.muted,
                        ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                item.message,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyMedium?.copyWith(height: 1.4),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _period,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Sil',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 21),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
