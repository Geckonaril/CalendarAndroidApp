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
