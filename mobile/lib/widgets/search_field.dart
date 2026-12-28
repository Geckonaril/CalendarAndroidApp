import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'common.dart';

/// Üst çubukta duran arama kutusu.
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool autofocus;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.autofocus = false,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 16),
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TextField(
        controller: controller,
        autofocus: autofocus,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onTapOutside: (_) => hideKeyboard(),
        decoration: InputDecoration(
          hintText: hint,
          fillColor: context.colors.sheet,
          isDense: true,
          prefixIcon: const Icon(Icons.search_rounded, size: 22),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Aramayı temizle',
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
        ),
      ),
    ),
  );
}
