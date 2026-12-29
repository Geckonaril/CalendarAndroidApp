import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../models/admin_models.dart';
import '../../services/admin_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/dates.dart';
import '../../utils/layout.dart';
import '../../widgets/common.dart';
import '../../widgets/user_avatar.dart';

/// Tek bir kullanıcının bilgileri; yetki, askıya alma ve silme.
/// Etkinliklerin içeriği kişisel olduğu için gösterilmez.
class AdminUserScreen extends StatefulWidget {
  final AdminUser user;

  const AdminUserScreen({super.key, required this.user});

  @override
  State<AdminUserScreen> createState() => _AdminUserScreenState();
}

class _AdminUserScreenState extends State<AdminUserScreen> {
  late final AdminService _admin = AppScope.of(context).admin;
  late AdminUser _user = widget.user;

  bool _isBusy = false;

  String get _name => _user.user.name;

  bool get _isSelf => _user.user.id == AppScope.of(context).user?.id;

  Future<void> _run(Future<AdminUser> Function() action, String message) async {
    setState(() => _isBusy = true);

    final isDone = await runWithErrorMessage(context, () async {
      final updated = await action();
      if (mounted) setState(() => _user = updated);
    });
    if (!mounted) return;

    setState(() => _isBusy = false);
    if (isDone) showMessage(context, message);
  }

  Future<void> _setAdmin(bool isAdmin) async {
    final confirmed = await confirm(
      context,
      title: isAdmin
          ? '$_name yönetici yapılsın mı?'
          : '$_name yöneticilikten çıkarılsın mı?',
      message: isAdmin
          ? 'Kullanıcıları, hazır kategorileri ve duyuruları yönetebilir.'
          : 'Yönetim ekranlarına erişimi hemen kesilir.',
      action: isAdmin ? 'Yönetici yap' : 'Yetkiyi al',
      destructive: !isAdmin,
    );
    if (!confirmed || !mounted) return;

    await _run(
      () => _admin.setRole(_user.user.id, isAdmin: isAdmin),
      isAdmin ? '$_name artık yönetici' : '$_name artık yönetici değil',
    );
  }

  Future<void> _setActive(bool isActive) async {
    if (!isActive) {
      final confirmed = await confirm(
        context,
        title: '$_name askıya alınsın mı?',
        message:
            'Açık oturumu hemen kapanır ve yeniden giriş yapamaz. '
            'Etkinlikleri silinmez.',
        action: 'Askıya al',
      );
      if (!confirmed || !mounted) return;
    }

    await _run(
      () => _admin.setActive(_user.user.id, isActive: isActive),
      isActive ? 'Hesap yeniden açıldı' : 'Hesap askıya alındı',
    );
  }

  Future<void> _resetPassword() async {
    final confirmed = await confirm(
      context,
      title: '$_name için parola sıfırlansın mı?',
      message:
          'Açık oturumları kapanır ve yalnızca vereceğin geçici '
          'parolayla giriş yapabilir.',
      action: 'Sıfırla',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isBusy = true);
    String? password;
    await runWithErrorMessage(context, () async {
      password = await _admin.resetPassword(_user.user.id);
    });
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (password case final value?) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _TemporaryPasswordDialog(password: value),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await confirm(
      context,
      title: '$_name silinsin mi?',
      message:
          'Hesap, ${_user.calendarCount} takvim ve ${_user.eventCount} '
          'etkinlikle birlikte kalıcı olarak silinir. Bu işlem geri alınamaz.',
      action: 'Kalıcı olarak sil',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isBusy = true);
    final isDeleted = await runWithErrorMessage(
      context,
      () => _admin.deleteUser(_user.user.id),
    );
    if (!mounted) return;

    if (isDeleted) {
      showMessage(context, '$_name silindi');
      Navigator.of(context).pop();
    } else {
      setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kullanıcı')),
      body: ListView(
        padding: context.pagePadding(top: 8),
        children: [
          UserHeader(user: _user.user, isActive: _user.isActive),
          const SizedBox(height: 20),
          GroupCard(
            children: [
              _InfoRow(
                icon: Icons.person_add_alt_outlined,
                label: 'Kayıt tarihi',
                value: Dates.medium(_user.createdAt),
              ),
              _InfoRow(
                icon: Icons.login_rounded,
                label: 'Son giriş',
                value: switch (_user.lastLoginAt) {
                  final time? => '${Dates.medium(time)}, ${Dates.time(time)}',
                  null => 'Bilinmiyor',
                },
              ),
              _InfoRow(
                icon: Icons.calendar_today_outlined,
                label: 'Takvim',
                value: '${_user.calendarCount}',
              ),
              _InfoRow(
                icon: Icons.event_note_outlined,
                label: 'Etkinlik',
                value: '${_user.eventCount}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isSelf)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Bu senin hesabın. Yetkini, hesabının durumunu ve silinmesini '
                'yalnızca başka bir yönetici değiştirebilir.',
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.muted,
                  height: 1.4,
                ),
              ),
            )
          else
            _buildActions(),
        ],
      ),
    );
  }

  Widget _buildActions() => GroupCard(
    children: [
      SwitchListTile(
        secondary: const Icon(Icons.admin_panel_settings_outlined),
        title: const Text('Yönetici yetkisi'),
        value: _user.user.isAdmin,
        onChanged: _isBusy ? null : _setAdmin,
      ),
      SwitchListTile(
        secondary: const Icon(Icons.lock_open_rounded),
        title: const Text('Hesap açık'),
        subtitle: _user.isActive ? null : const Text('Giriş yapamaz'),
        value: _user.isActive,
        onChanged: _isBusy ? null : _setActive,
      ),
      ListTile(
        enabled: !_isBusy,
        leading: const Icon(Icons.lock_reset_rounded),
        title: const Text('Parolayı sıfırla'),
        onTap: _resetPassword,
      ),
      ListTile(
        enabled: !_isBusy,
        leading: Icon(
          Icons.delete_outline_rounded,
          color: context.scheme.error,
        ),
        title: Text(
          'Hesabı sil',
          style: TextStyle(color: context.scheme.error),
        ),
        onTap: _delete,
      ),
    ],
  );
}

/// Geçici parola bir daha gösterilemez; kapatmadan kopyalanabilir.
class _TemporaryPasswordDialog extends StatelessWidget {
  final String password;

  const _TemporaryPasswordDialog({required this.password});

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Geçici parola'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectableText(
          password,
          textAlign: TextAlign.center,
          style: context.text.headlineSmall?.copyWith(letterSpacing: 1.5),
        ),
        const SizedBox(height: 14),
        Text(
          'Bu parola bir daha gösterilmez. Kullanıcıya ilet ve giriş '
          'yaptıktan sonra Hesabım ekranından değiştirmesini söyle.',
          style: context.text.bodyMedium?.copyWith(height: 1.45),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Clipboard.setData(ClipboardData(text: password)),
        child: const Text('Kopyala'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Tamam'),
      ),
    ],
  );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: Text(
      value,
      style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
    ),
  );
}
