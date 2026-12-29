import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../theme/app_colors.dart';

/// Kullanıcının adının baş harflerini gösteren daire.
class UserAvatar extends StatelessWidget {
  final AppUser user;
  final double radius;

  /// Askıya alınmış hesaplar soluk gösterilir.
  final bool isDimmed;

  const UserAvatar(
    this.user, {
    super.key,
    this.radius = 23,
    this.isDimmed = false,
  });

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: isDimmed ? context.colors.faint : context.scheme.primary,
    child: Text(
      user.initials,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: radius * 0.7,
        fontWeight: FontWeight.w700,
        color: isDimmed ? context.colors.sheet : context.scheme.onPrimary,
      ),
    ),
  );
}

/// Hesap ekranlarının üstündeki büyük avatar, ad ve e-posta.
class UserHeader extends StatelessWidget {
  final AppUser user;
  final bool isActive;

  const UserHeader({super.key, required this.user, this.isActive = true});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      UserAvatar(user, radius: 36, isDimmed: !isActive),
      const SizedBox(height: 12),
      Text(
        user.name,
        textAlign: TextAlign.center,
        style: context.text.headlineSmall,
      ),
      const SizedBox(height: 2),
      SelectableText(
        user.email,
        textAlign: TextAlign.center,
        style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: [
          StatusBadge(user.isAdmin ? 'Yönetici' : 'Kullanıcı'),
          if (!isActive) StatusBadge('Askıda', color: context.scheme.error),
        ],
      ),
    ],
  );
}

/// "Yönetici", "Askıda" gibi kısa durum etiketi.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color? color;

  const StatusBadge(this.label, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.scheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: context.text.labelMedium?.copyWith(fontSize: 11.5, color: color),
      ),
    );
  }
}
