import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/app_user.dart';
import '../theme/app_colors.dart';
import 'form_sheet.dart';
import 'password_field.dart';

/// Kullanıcının adını değiştirir; yeni bilgileri döndürür.
Future<AppUser?> showNameForm(BuildContext context, AppUser user) =>
    showFormSheet(context, (_) => _NameForm(user: user));

/// Parolayı değiştirir; değiştiyse true döner.
Future<bool> showPasswordForm(BuildContext context) async =>
    await showFormSheet<bool>(context, (_) => const _PasswordForm()) ?? false;

/// Hesabı silmeden önce parola ister; silindiyse true döner.
Future<bool> showAccountDeletionForm(BuildContext context) async =>
    await showFormSheet<bool>(context, (_) => const _DeletionForm()) ?? false;

/// Hesap formlarının ortak kaydetme akışı.
mixin _SavesForm<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool isSaving = false;
  String? error;

  /// Kaydeder; başarılıysa [result] ile kapanır.
  Future<void> save<R>(
    Future<R> Function() action,
    Object? Function(R) result,
  ) async {
    if (!formKey.currentState!.validate()) return;

    setState(() {
      isSaving = true;
      error = null;
    });

    late final R value;
    final message = await submitForm(() async => value = await action());
    if (!mounted) return;

    if (message == null) {
      Navigator.pop(context, result(value));
    } else {
      setState(() {
        isSaving = false;
        error = message;
      });
    }
  }
}

class _NameForm extends StatefulWidget {
  final AppUser user;

  const _NameForm({required this.user});

  @override
  State<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<_NameForm> with _SavesForm {
  late final _name = TextEditingController(text: widget.user.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() => save(
    () => AppScope.of(context).auth.rename(_name.text.trim()),
    (user) => user,
  );

  @override
  Widget build(BuildContext context) => FormSheet(
    formKey: formKey,
    title: 'Adını değiştir',
    submitLabel: 'Kaydet',
    isSaving: isSaving,
    error: error,
    onSubmit: _submit,
    children: [
      TextFormField(
        controller: _name,
        autofocus: true,
        maxLength: 100,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => _submit(),
        decoration: const InputDecoration(
          hintText: 'Ad Soyad',
          counterText: '',
          prefixIcon: Icon(Icons.person_outline_rounded),
        ),
        validator: (value) => (value ?? '').trim().length < 2
            ? 'Adın en az 2 karakter olmalı.'
            : null,
      ),
    ],
  );
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm();

  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> with _SavesForm {
  final _current = TextEditingController();
  final _next = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  void _submit() => save(
    () =>
        AppScope.of(context).auth
            .changePassword(current: _current.text, next: _next.text),
    (_) => true,
  );

  @override
  Widget build(BuildContext context) => FormSheet(
    formKey: formKey,
    title: 'Parolanı değiştir',
    submitLabel: 'Değiştir',
    isSaving: isSaving,
    error: error,
    onSubmit: _submit,
    children: [
      PasswordField(
        controller: _current,
        hint: 'Mevcut parola',
        textInputAction: TextInputAction.next,
      ),
      const SizedBox(height: 12),
      PasswordField(
        controller: _next,
        hint: 'Yeni parola',
        isNew: true,
        onSubmitted: _submit,
      ),
      const SizedBox(height: 12),
      Text(
        'Diğer cihazlardaki oturumların kapanır.',
        style: context.text.bodySmall?.copyWith(color: context.colors.muted),
      ),
    ],
  );
}

class _DeletionForm extends StatefulWidget {
  const _DeletionForm();

  @override
  State<_DeletionForm> createState() => _DeletionFormState();
}

class _DeletionFormState extends State<_DeletionForm> with _SavesForm {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() => save(
    () => AppScope.of(context).auth.deleteAccount(_password.text),
    (_) => true,
  );

  @override
  Widget build(BuildContext context) => FormSheet(
    formKey: formKey,
    title: 'Hesabını sil',
    submitLabel: 'Kalıcı olarak sil',
    isDestructive: true,
    isSaving: isSaving,
    error: error,
    onSubmit: _submit,
    children: [
      Text(
        'Tüm takvimlerin, etkinliklerin ve kategorilerin kalıcı olarak '
        'silinir. Bu işlem geri alınamaz. Onaylamak için parolanı gir.',
        style: context.text.bodyMedium?.copyWith(height: 1.45),
      ),
      const SizedBox(height: 14),
      PasswordField(controller: _password, onSubmitted: _submit),
    ],
  );
}
