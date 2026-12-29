import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_logo.dart';
import '../widgets/common.dart';
import '../widgets/password_field.dart';

/// Giriş ve kayıt ekranı.
class AuthScreen extends StatefulWidget {
  final AuthService auth;
  final ValueChanged<AppUser> onAuthenticated;

  const AuthScreen({
    super.key,
    required this.auth,
    required this.onAuthenticated,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _isRegister = false;
  bool _isBusy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    hideKeyboard();
    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      final email = _email.text.trim();
      final user = _isRegister
          ? await widget.auth.register(
              name: _name.text.trim(),
              email: email,
              password: _password.text,
            )
          : await widget.auth.login(email: email, password: _password.text);

      TextInput.finishAutofillContext();
      if (mounted) widget.onAuthenticated(user);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showPasswordHelp() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Parolanı mı unuttun?'),
      content: const Text(
        'Yöneticinden hesabın için geçici bir parola iste. Giriş yaptıktan '
        'sonra Hesabım ekranından kendi parolanı belirleyebilirsin.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tamam'),
        ),
      ],
    ),
  );

  void _switchMode() {
    _formKey.currentState?.reset();
    _password.clear();

    setState(() {
      _isRegister = !_isRegister;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: AppLogo(size: 76)),
                      const SizedBox(height: 20),
                      Text(
                        'Takvim+',
                        textAlign: TextAlign.center,
                        style: context.text.headlineMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _isRegister
                            ? 'Planlarını düzenlemeye başla'
                            : 'Takvimine yeniden hoş geldin',
                        textAlign: TextAlign.center,
                        style: context.text.bodyLarge?.copyWith(
                          color: context.colors.muted,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _buildFields(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: _isBusy ? null : _switchMode,
                        child: Text(
                          _isRegister
                              ? 'Hesabın var mı? Giriş yap'
                              : 'Hesabın yok mu? Kayıt ol',
                        ),
                      ),
                      if (!_isRegister)
                        TextButton(
                          onPressed: _isBusy ? null : _showPasswordHelp,
                          child: Text(
                            'Parolamı unuttum',
                            style: TextStyle(color: context.colors.muted),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFields() => [
    if (_isRegister) ...[
      TextFormField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.name],
        decoration: const InputDecoration(
          hintText: 'Ad Soyad',
          prefixIcon: Icon(Icons.person_outline_rounded),
        ),
        validator: (value) => (value ?? '').trim().length < 2
            ? 'Adın en az 2 karakter olmalı.'
            : null,
      ),
      const SizedBox(height: 12),
    ],
    TextFormField(
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      autofillHints: const [AutofillHints.email],
      decoration: const InputDecoration(
        hintText: 'E-posta',
        prefixIcon: Icon(Icons.mail_outline_rounded),
      ),
      validator: (value) => _emailPattern.hasMatch((value ?? '').trim())
          ? null
          : 'Geçerli bir e-posta adresi gir.',
    ),
    const SizedBox(height: 12),
    PasswordField(
      // Giriş ve kayıt arasında geçince alan yenilenir.
      key: ValueKey(_isRegister),
      controller: _password,
      isNew: _isRegister,
      onSubmitted: _submit,
    ),
    if (_error != null) ...[
      const SizedBox(height: 14),
      _ErrorBox(message: _error!),
    ],
    const SizedBox(height: 20),
    SubmitButton(
      label: _isRegister ? 'Hesap Oluştur' : 'Giriş Yap',
      isBusy: _isBusy,
      onPressed: _submit,
    ),
  ];
}

class _ErrorBox extends StatelessWidget {
  final String message;

  const _ErrorBox({required this.message});

  @override
  Widget build(BuildContext context) {
    final color = context.scheme.error;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: context.text.bodyMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
