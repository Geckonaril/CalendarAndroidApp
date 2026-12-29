import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme/app_colors.dart';
import '../utils/layout.dart';
import '../widgets/account_forms.dart';
import '../widgets/common.dart';
import '../widgets/user_avatar.dart';

/// Kullanıcının hesabı: ad, parola, çıkış ve hesabı silme.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  /// Önce onay ister; menüden ve hesap ekranından kullanılır.
  static Future<void> confirmLogout(BuildContext context) async {
    final scope = AppScope.of(context);

    final confirmed = await confirm(
      context,
      title: 'Çıkış yapılsın mı?',
      message: 'Etkinliklerin hesabında kalır; yeniden giriş yapınca görünür.',
      action: 'Çıkış yap',
      destructive: false,
    );
    if (confirmed) await scope.logout();
  }

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  /// Oturum kapanırken bile çizilebilsin diye saklanır.
  late var _user = AppScope.of(context).user!;

  Future<void> _rename() async {
    final scope = AppScope.of(context);
    final updated = await showNameForm(context, _user);
    if (updated == null) return;

    scope.onUserChanged(updated);
    if (!mounted) return;
    setState(() => _user = updated);
    showMessage(context, 'Adın güncellendi');
  }

  Future<void> _changePassword() async {
    final isChanged = await showPasswordForm(context);
    if (isChanged && mounted) showMessage(context, 'Parolan değiştirildi');
  }

  Future<void> _delete() async {
    final scope = AppScope.of(context);
    if (await showAccountDeletionForm(context)) {
      await scope.logout(isAccountDeleted: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chevron = Icon(
      Icons.chevron_right_rounded,
      color: context.colors.faint,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Hesabım')),
      body: ListView(
        padding: context.pagePadding(top: 8),
        children: [
          UserHeader(user: _user),
          const SizedBox(height: 20),
          GroupCard(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: const Text('Adını değiştir'),
                trailing: chevron,
                onTap: _rename,
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded),
                title: const Text('Parolanı değiştir'),
                trailing: chevron,
                onTap: _changePassword,
              ),
              ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Çıkış yap'),
                onTap: () => AccountScreen.confirmLogout(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GroupCard(
            children: [
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: context.scheme.error,
                ),
                title: Text(
                  'Hesabımı sil',
                  style: TextStyle(color: context.scheme.error),
                ),
                onTap: _delete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
