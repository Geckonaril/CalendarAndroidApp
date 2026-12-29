import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../models/admin_models.dart';
import '../../state/admin_users_controller.dart';
import '../../theme/app_colors.dart';
import '../../utils/layout.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_button.dart';
import '../../widgets/paged_list.dart';
import '../../widgets/search_field.dart';
import '../../widgets/user_avatar.dart';
import 'admin_user_screen.dart';

/// Kullanıcı listesi: ad veya e-postayla arama, rol ve durum filtresi.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  late final AdminUsersController _search;
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search = AdminUsersController(AppScope.of(context).admin);
  }

  @override
  void dispose() {
    _search.dispose();
    _text.dispose();
    super.dispose();
  }

  void _clearText() {
    _text.clear();
    _search.setText('');
  }

  Future<void> _open(AdminUser user) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AdminUserScreen(user: user)),
    );
    if (mounted) await _search.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: SearchField(
          controller: _text,
          hint: 'Ad veya e-posta ara',
          onChanged: _search.setText,
          onClear: _clearText,
        ),
      ),
      body: Column(
        children: [
          ListenableBuilder(
            listenable: _search,
            builder: (context, _) => _buildFilters(),
          ),
          Expanded(
            child: PagedList<AdminUser>(
              search: _search,
              itemBuilder: (context, users, index) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _UserCard(
                  key: ValueKey(users[index].user.id),
                  user: users[index],
                  onTap: () => _open(users[index]),
                ),
              ),
              emptyBuilder: (_) => const EmptyState(
                icon: Icons.person_search_outlined,
                title: 'Eşleşen kullanıcı bulunamadı',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() => SizedBox(
    height: 52,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: context.pagePadding().copyWith(top: 6, bottom: 6),
      children: [
        for (final filter in UserFilter.values)
          FilterButton(
            label: filter == _search.filter && _search.total != null
                ? '${filter.label} (${_search.total})'
                : filter.label,
            isSelected: filter == _search.filter,
            onTap: () => _search.setFilter(filter),
          ),
      ],
    ),
  );
}

class _UserCard extends StatelessWidget {
  final AdminUser user;
  final VoidCallback onTap;

  const _UserCard({super.key, required this.user, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.fromLTRB(14, 4, 12, 4),
      leading: UserAvatar(user.user, radius: 20, isDimmed: !user.isActive),
      title: Text(user.user.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        user.user.email,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!user.isActive)
            StatusBadge('Askıda', color: context.scheme.error)
          else if (user.user.isAdmin)
            const StatusBadge('Yönetici'),
          Icon(Icons.chevron_right_rounded, color: context.colors.faint),
        ],
      ),
      onTap: onTap,
    ),
  );
}
