import 'package:flutter/material.dart';

/// API'nin kabul ettiği en kısa parola.
const minimumPasswordLength = 10;

/// Göster/gizle düğmesi olan parola alanı.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;

  /// Yeni parola belirleniyorsa uzunluğu denetlenir ve söylenir.
  final bool isNew;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;

  const PasswordField({
    super.key,
    required this.controller,
    this.hint = 'Parola',
    this.isNew = false,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _isHidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _isHidden,
    enableSuggestions: false,
    autocorrect: false,
    textInputAction: widget.textInputAction,
    autofillHints: [
      widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
    ],
    onFieldSubmitted: (_) => widget.onSubmitted?.call(),
    decoration: InputDecoration(
      hintText: widget.hint,
      helperText: widget.isNew ? 'En az $minimumPasswordLength karakter' : null,
      prefixIcon: const Icon(Icons.lock_outline_rounded),
      suffixIcon: IconButton(
        tooltip: _isHidden ? 'Parolayı göster' : 'Parolayı gizle',
        onPressed: () => setState(() => _isHidden = !_isHidden),
        icon: Icon(
          _isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
    validator: (value) {
      if (value == null || value.isEmpty) return 'Parolanı gir.';
      if (widget.isNew && value.length < minimumPasswordLength) {
        return 'En az $minimumPasswordLength karakter kullan.';
      }
      return null;
    },
  );
}
