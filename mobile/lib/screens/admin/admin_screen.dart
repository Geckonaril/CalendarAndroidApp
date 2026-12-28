import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/admin_models.dart';
import '../../services/admin_service.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common.dart';
import 'admin_announcements_screen.dart';
import 'admin_categories_screen.dart';
import 'admin_users_screen.dart';

/// Yönetim ana ekranı: özet sayılar ve yönetim bölümleri.
/// Menüde yalnızca yöneticilere görünür; API yetkiyi ayrıca denetler.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final AdminService _admin = AppScope.of(context).admin;

  AdminStats? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final stats = await _admin.stats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _error = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  /// Bölümde değişiklik yapılmış olabilir; dönünce sayılar yenilenir.
  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;

    return Scaffold(
      appBar: AppBar(title: const Text('Yönetim')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            if (stats != null)
              ..._buildContent(stats)
            else if (_error case final error?)
              LoadError(message: error, onRetry: _load)
            else
              const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContent(AdminStats stats) => [
    Row(
      children: [
        Expanded(
          child: _StatCard(
            icon: Icons.group_outlined,
            value: stats.userCount,
            label: 'kullanıcı',
            detail: stats.newUserCount == 0
                ? 'Son 7 günde yeni kayıt yok'
                : 'Son 7 günde ${stats.newUserCount} yeni kayıt',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            icon: Icons.event_note_outlined,
            value: stats.eventCount,
            label: 'etkinlik',
            detail: 'Toplam ${stats.calendarCount} takvimde',
          ),
        ),
      ],
    ),
    const SectionLabel(
      'Yönetim bölümleri',
      padding: EdgeInsets.fromLTRB(8, 24, 8, 8),
    ),
    GroupCard(
      children: [
        _SectionTile(
          icon: Icons.manage_accounts_outlined,
          title: 'Kullanıcılar',
          subtitle: [
            '${stats.adminCount} yönetici',
            if (stats.suspendedCount > 0) '${stats.suspendedCount} askıda',
          ].join(' · '),
          onTap: () => _open(const AdminUsersScreen()),
        ),
        _SectionTile(
          icon: Icons.sell_outlined,
          title: 'Hazır kategoriler',
          subtitle: 'Herkese açık ${stats.systemCategoryCount} kategori',
          onTap: () => _open(const AdminCategoriesScreen()),
        ),
        _SectionTile(
          icon: Icons.campaign_outlined,
          title: 'Duyurular',
          subtitle: stats.activeAnnouncementCount == 0
              ? 'Yayında duyuru yok'
              : '${stats.activeAnnouncementCount} duyuru yayında',
          onTap: () => _open(const AdminAnnouncementsScreen()),
        ),
      ],
    ),
  ];
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final int value;
  final String label;
  final String detail;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: context.scheme.primary),
            const SizedBox(height: 12),
            Text('$value', style: context.text.headlineMedium),
            Text(label, style: context.text.titleSmall),
            const SizedBox(height: 6),
            Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(
                color: context.colors.muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SectionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SectionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: Icon(Icons.chevron_right_rounded, color: context.colors.faint),
    onTap: onTap,
  );
}
