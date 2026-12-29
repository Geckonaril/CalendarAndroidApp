import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/event_category.dart';
import '../theme/app_colors.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';
import 'common.dart';
import 'form_sheet.dart';

/// Kategori oluşturma veya düzenleme formunu alttan açar.
/// Kaydedilirse kategorinin son hâlini döndürür. [save] verilmezse
/// kullanıcının kendi kategorisi olarak kaydedilir.
Future<EventCategory?> showCategoryForm(
  BuildContext context, {
  EventCategory? category,
  SaveCategory? save,
}) => showFormSheet(
  context,
  (_) => _CategoryForm(
    category: category,
    save: save ?? AppScope.of(context).store.saveCategory,
  ),
);

typedef SaveCategory = Future<EventCategory> Function({
  int? id,
  required String name,
  required String colorHex,
  required String iconKey,
});

class _CategoryForm extends StatefulWidget {
  final EventCategory? category;
  final SaveCategory save;

  const _CategoryForm({this.category, required this.save});

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  final _formKey = GlobalKey<FormState>();

  late final _name = TextEditingController(text: widget.category?.name);
  late String _colorHex = widget.category?.colorHex ?? colorOptions[9].hex;
  late String _iconKey = widget.category?.iconKey ?? 'star';

  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    EventCategory? saved;
    final error = await submitForm(() async {
      saved = await widget.save(
        id: widget.category?.id,
        name: _name.text.trim(),
        colorHex: _colorHex,
        iconKey: _iconKey,
      );
    });
    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context, saved);
    } else {
      setState(() {
        _isSaving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = context.toneOf(_colorHex);

    return FormSheet(
      formKey: _formKey,
      title: widget.category == null ? 'Yeni kategori' : 'Kategoriyi düzenle',
      submitLabel: widget.category == null ? 'Oluştur' : 'Kaydet',
      isSaving: _isSaving,
      error: _error,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _name,
          autofocus: widget.category == null,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Kategori adı',
            counterText: '',
            prefixIcon: Icon(categoryIcon(_iconKey), color: tone.accent),
          ),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Kategoriye bir ad ver.' : null,
        ),
        const SizedBox(height: 18),
        ColorPicker(
          selectedHex: _colorHex,
          onSelected: (hex) => setState(() => _colorHex = hex),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 8,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final MapEntry(:key, :value) in categoryIcons.entries)
              Semantics(
                button: true,
                selected: key == _iconKey,
                label: 'Simge: $key',
                excludeSemantics: true,
                child: InkResponse(
                  radius: 22,
                  onTap: () => setState(() => _iconKey = key),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: key == _iconKey
                            ? tone.accent
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        value,
                        size: 21,
                        color: key == _iconKey
                            ? tone.onAccent
                            : context.colors.muted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
