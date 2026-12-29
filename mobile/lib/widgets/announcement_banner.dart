import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/announcement.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import '../utils/layout.dart';

/// Ana ekranın üstündeki duyuru. Dokununca tamamı açılır,
/// kapatılınca bu telefonda bir daha gösterilmez.
class AnnouncementBanner extends StatelessWidget {
  const AnnouncementBanner({super.key});

  Future<void> _open(BuildContext context, Announcement item) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(item.title, style: context.text.titleLarge),
                const SizedBox(height: 4),
                Text(
                  Dates.full(item.createdAt),
                  style: context.text.bodySmall?.copyWith(
                    color: context.colors.muted,
                  ),
                ),
                const SizedBox(height: 14),
                SelectableText(
                  item.message,
                  style: context.text.bodyLarge?.copyWith(height: 1.5),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final announcements = AppScope.of(context).announcements;

    return ListenableBuilder(
      listenable: announcements,
      builder: (context, _) {
        final item = announcements.current;

        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: item == null
              ? const SizedBox(width: double.infinity)
              : _buildCard(context, item, () => announcements.dismiss(item)),
        );
      },
    );
  }

  Widget _buildCard(
    BuildContext context,
    Announcement item,
    VoidCallback onDismiss,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: Material(
      color: context.colors.selection,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, item),
        child: Padding(
          // Yatay telefonda takvime yer kalsın diye tek satıra iner.
          padding: EdgeInsets.fromLTRB(
            14,
            context.isShort ? 0 : 8,
            4,
            context.isShort ? 0 : 8,
          ),
          child: Row(
            children: [
              Icon(
                Icons.campaign_outlined,
                size: 22,
                semanticLabel: 'Duyuru',
                color: context.scheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall,
                    ),
                    if (!context.isShort)
                      Text(
                        item.message.replaceAll('\n', ' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(
                          color: context.colors.muted,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Duyuruyu kapat',
                visualDensity: context.isShort ? VisualDensity.compact : null,
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
