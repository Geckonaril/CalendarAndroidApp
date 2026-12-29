import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/announcement.dart';
import '../theme/app_colors.dart';
import '../utils/dates.dart';
import 'form_sheet.dart';

/// Duyuru yayınlama veya düzenleme formu. Kaydedilirse true döner.
Future<bool> showAnnouncementForm(
  BuildContext context, {
  Announcement? announcement,
}) async =>
    await showFormSheet<bool>(
      context,
      (_) => _AnnouncementForm(announcement: announcement),
    ) ??
    false;

class _AnnouncementForm extends StatefulWidget {
  final Announcement? announcement;

  const _AnnouncementForm({this.announcement});

  @override
  State<_AnnouncementForm> createState() => _AnnouncementFormState();
}

class _AnnouncementFormState extends State<_AnnouncementForm> {
  final _formKey = GlobalKey<FormState>();

  late final _title = TextEditingController(text: widget.announcement?.title);
  late final _message = TextEditingController(
    text: widget.announcement?.message,
  );
  late DateTime? _expiresAt = widget.announcement?.expiresAt;

  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickEnd() async {
    final today = Dates.today();
    final current = _expiresAt;

    final picked = await showDatePicker(
      context: context,
      helpText: 'Gösterileceği son gün',
      initialDate: current == null || current.isBefore(today)
          ? Dates.addDays(today, 7)
          : current,
      firstDate: today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (picked == null) return;

    // Seçilen gün boyunca gösterilir.
    setState(
      () =>
          _expiresAt = DateTime(picked.year, picked.month, picked.day, 23, 59),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final error = await submitForm(
      () => AppScope.of(context).admin.saveAnnouncement(
        id: widget.announcement?.id,
        title: _title.text.trim(),
        message: _message.text.trim(),
        expiresAt: _expiresAt,
      ),
    );
    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isSaving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.announcement == null;
    final expiresAt = _expiresAt;

    return FormSheet(
      formKey: _formKey,
      title: isNew ? 'Yeni duyuru' : 'Duyuruyu düzenle',
      submitLabel: isNew ? 'Yayınla' : 'Kaydet',
      isSaving: _isSaving,
      error: _error,
      onSubmit: _save,
      children: [
        TextFormField(
          controller: _title,
          autofocus: isNew,
          maxLength: 120,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            hintText: 'Başlık',
            counterText: '',
          ),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Duyuruya bir başlık ver.' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _message,
          maxLength: 1000,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Kullanıcılara ne söylemek istiyorsun?',
            counterText: '',
          ),
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Duyuru metnini yaz.' : null,
        ),
        const SizedBox(height: 12),
        Material(
          color: context.colors.raised,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.event_busy_outlined),
            title: Text(
              expiresAt == null
                  ? 'Süresiz gösterilir'
                  : 'Son gün: ${Dates.medium(expiresAt)}',
            ),
            trailing: expiresAt == null
                ? Icon(Icons.chevron_right_rounded, color: context.colors.faint)
                : IconButton(
                    tooltip: 'Bitiş tarihini kaldır',
                    onPressed: () => setState(() => _expiresAt = null),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
            onTap: _pickEnd,
          ),
        ),
      ],
    );
  }
}
