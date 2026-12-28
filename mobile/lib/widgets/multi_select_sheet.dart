import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Çoklu seçim listesindeki satır.
typedef SelectOption = ({int id, String label, Widget leading});

/// Birden çok seçenek işaretletir. Vazgeçilirse null, "Temizle" ile
/// boş küme döner.
Future<Set<int>?> showMultiSelect(
  BuildContext context, {
  required String title,
  required List<SelectOption> options,
  required Set<int> selected,
}) => showModalBottomSheet<Set<int>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) =>
      _MultiSelectSheet(title: title, options: options, selected: selected),
);

class _MultiSelectSheet extends StatefulWidget {
  final String title;
  final List<SelectOption> options;
  final Set<int> selected;

  const _MultiSelectSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  @override
  State<_MultiSelectSheet> createState() => _MultiSelectSheetState();
}

class _MultiSelectSheetState extends State<_MultiSelectSheet> {
  late final Set<int> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
          child: Text(widget.title, style: context.text.titleLarge),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final option in widget.options)
                CheckboxListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  secondary: SizedBox.square(
                    dimension: 24,
                    child: Center(child: option.leading),
                  ),
                  title: Text(option.label),
                  value: _selected.contains(option.id),
                  onChanged: (isSelected) => setState(
                    () => isSelected!
                        ? _selected.add(option.id)
                        : _selected.remove(option.id),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, <int>{}),
                  child: const Text('Temizle'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, _selected),
                  child: const Text('Uygula'),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
