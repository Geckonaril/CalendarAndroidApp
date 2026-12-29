import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../theme/app_colors.dart';
import 'common.dart';

/// Klavyeyle birlikte yukarı kayan form sayfası açar.
Future<T?> showFormSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    );

/// Formu kaydeder; hata varsa gösterilecek metni döndürür.
/// Bildirimler formun arkasında kalacağı için hata form içinde yazılır.
Future<String?> submitForm(Future<void> Function() save) async {
  try {
    await save();
    return null;
  } on ApiException catch (error) {
    return error.message;
  }
}

/// Takvim ve kategori formlarının ortak düzeni.
class FormSheet extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String title;
  final String submitLabel;
  final bool isSaving;

  /// Geri alınamayan işlemlerde düğme kırmızı olur.
  final bool isDestructive;
  final String? error;
  final VoidCallback onSubmit;
  final List<Widget> children;

  const FormSheet({
    super.key,
    required this.formKey,
    required this.title,
    required this.submitLabel,
    required this.isSaving,
    this.isDestructive = false,
    required this.error,
    required this.onSubmit,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: context.text.titleLarge),
                const SizedBox(height: 18),
                ...children,
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error!,
                        style: context.text.bodyMedium?.copyWith(
                          color: context.scheme.error,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                SubmitButton(
                  label: submitLabel,
                  isBusy: isSaving,
                  isDestructive: isDestructive,
                  onPressed: onSubmit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
