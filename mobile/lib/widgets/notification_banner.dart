import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme/app_colors.dart';

/// Bildirimler kapalıyken hatırlatıcıların gelmeyeceğini söyler ve
/// tek dokunuşla açmayı önerir. Açıkken yer kaplamaz.
class NotificationBanner extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const NotificationBanner({super.key, this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([scope.reminders, scope.settings]),
      builder: (context, _) {
        if (!scope.reminders.isBlocked) return const SizedBox.shrink();

        return Container(
          margin: margin,
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          decoration: BoxDecoration(
            color: context.colors.selection,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                Icons.notifications_off_outlined,
                size: 20,
                color: context.scheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Bildirimler kapalı, hatırlatıcılar gelmez.',
                  style: context.text.bodyMedium,
                ),
              ),
              TextButton(
                onPressed: scope.reminders.unblock,
                child: const Text('Aç'),
              ),
            ],
          ),
        );
      },
    );
  }
}
