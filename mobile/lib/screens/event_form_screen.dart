import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import '../services/event_service.dart';
import '../utils/date_utils.dart';

/// Etkinlik oluşturma ve düzenleme ekranı.
///
/// [event] verilirse düzenleme modunda açılır.
/// Kaydetme veya silme başarılı olursa `true` ile kapanır.
class EventFormScreen extends StatefulWidget {
  final CalendarEvent? event;
  final DateTime? initialDate;
  final EventService? service;

  const EventFormScreen({
    super.key,
    this.event,
    this.initialDate,
    this.service,
  });

  bool get isEdit => event != null;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  static const mor = Color(0xFF6655D9);

  final formKey = GlobalKey<FormState>();

  late final EventService service;
  late final TextEditingController titleController;
  late final TextEditingController locationController;
  late final TextEditingController descriptionController;

  late DateTime startDate;
  late TimeOfDay startTime;
  late DateTime endDate;
  late TimeOfDay endTime;
  late bool isAllDay;

  bool saving = false;

  @override
  void initState() {
    super.initState();

    service = widget.service ?? EventService();

    final event = widget.event;

    titleController = TextEditingController(text: event?.title ?? '');
    locationController = TextEditingController(text: event?.location ?? '');
    descriptionController = TextEditingController(
      text: event?.description ?? '',
    );

    if (event != null) {
      isAllDay = event.isAllDay;
      startDate = TarihYardimci.gunBasi(event.start);
      startTime = TimeOfDay.fromDateTime(event.start);
      endDate = TarihYardimci.gunBasi(event.end);
      endTime = TimeOfDay.fromDateTime(event.end);
    } else {
      isAllDay = false;

      final now = DateTime.now();
      final day = TarihYardimci.gunBasi(widget.initialDate ?? now);

      // Bugün için bir sonraki tam saat, diğer günler için 09:00.
      final startHour = TarihYardimci.ayniGun(day, now)
          ? (now.hour + 1).clamp(0, 23)
          : 9;

      final start = DateTime(day.year, day.month, day.day, startHour);
      final end = start.add(const Duration(hours: 1));

      startDate = day;
      startTime = TimeOfDay.fromDateTime(start);
      endDate = TarihYardimci.gunBasi(end);
      endTime = TimeOfDay.fromDateTime(end);
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    locationController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  DateTime get startValue => isAllDay
      ? startDate
      : DateTime(
          startDate.year,
          startDate.month,
          startDate.day,
          startTime.hour,
          startTime.minute,
        );

  DateTime get endValue => isAllDay
      ? DateTime(endDate.year, endDate.month, endDate.day, 23, 59)
      : DateTime(
          endDate.year,
          endDate.month,
          endDate.day,
          endTime.hour,
          endTime.minute,
        );

  bool get rangeValid => !endValue.isBefore(startValue);

  Future<void> pickDate({required bool isStart}) async {
    final current = isStart ? startDate : endDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    setState(() {
      if (isStart) {
        // Başlangıç ileri alınırsa süreyi koruyarak bitişi de kaydır.
        final diff = picked.difference(startDate);
        startDate = picked;
        endDate = endDate.add(diff);
      } else {
        endDate = picked;
      }
    });
  }

  Future<void> pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? startTime : endTime,
    );

    if (picked == null) return;

    setState(() {
      if (isStart) {
        final oldStart = startValue;
        final duration = endValue.difference(oldStart);
        startTime = picked;

        final newEnd = startValue.add(
          duration.isNegative ? const Duration(hours: 1) : duration,
        );
        endDate = TarihYardimci.gunBasi(newEnd);
        endTime = TimeOfDay.fromDateTime(newEnd);
      } else {
        endTime = picked;
      }
    });
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;

    if (!rangeValid) {
      showMessage('Bitiş zamanı başlangıç zamanından önce olamaz.');
      return;
    }

    final event = CalendarEvent(
      id: widget.event?.id,
      title: titleController.text.trim(),
      location: emptyToNull(locationController.text),
      description: emptyToNull(descriptionController.text),
      start: startValue,
      end: endValue,
      isAllDay: isAllDay,
      calendarId: widget.event?.calendarId,
      categoryId: widget.event?.categoryId,
    );

    setState(() => saving = true);

    try {
      if (widget.isEdit) {
        await service.update(event);
      } else {
        await service.create(event);
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      showMessage(errorText(error));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> delete() async {
    final confirmed = await confirmDelete(context, widget.event!.title);
    if (confirmed != true) return;

    setState(() => saving = true);

    try {
      await service.delete(widget.event!.id!);

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      showMessage(errorText(error));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  static String? emptyToNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Widget dateTimeRow({required bool isStart}) {
    final date = isStart ? startDate : endDate;
    final time = isStart ? startTime : endTime;

    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            isStart ? 'Başlangıç' : 'Bitiş',
            style: const TextStyle(color: Color(0xFF746B9B)),
          ),
        ),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: saving ? null : () => pickDate(isStart: isStart),
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(TarihYardimci.kisaTarih(date)),
          ),
        ),
        if (!isAllDay) ...[
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: saving ? null : () => pickTime(isStart: isStart),
            icon: const Icon(Icons.schedule_rounded, size: 18),
            label: Text(TarihYardimci.saatOfDay(time)),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Etkinliği Düzenle' : 'Yeni Etkinlik'),
        actions: [
          if (widget.isEdit)
            IconButton(
              tooltip: 'Sil',
              onPressed: saving ? null : delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: formKey,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              TextFormField(
                controller: titleController,
                maxLength: 200,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Başlık',
                  prefixIcon: Icon(Icons.title_rounded),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Başlık gerekli.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 8),

              // ListTile dalga efektinin görünmesi için Material kullanılır.
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Tüm gün'),
                        value: isAllDay,
                        onChanged: saving
                            ? null
                            : (value) => setState(() => isAllDay = value),
                      ),
                      dateTimeRow(isStart: true),
                      const SizedBox(height: 8),
                      dateTimeRow(isStart: false),
                      if (!rangeValid)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Bitiş zamanı başlangıçtan önce olamaz.',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: locationController,
                maxLength: 250,
                decoration: const InputDecoration(
                  labelText: 'Konum',
                  prefixIcon: Icon(Icons.place_outlined),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 8),

              TextFormField(
                controller: descriptionController,
                maxLength: 2000,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Açıklama',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_rounded),
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 16),

              FilledButton.icon(
                onPressed: saving ? null : save,
                style: FilledButton.styleFrom(
                  backgroundColor: mor,
                  padding: const EdgeInsets.all(16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(widget.isEdit ? 'Değişiklikleri Kaydet' : 'Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Silme onayı için ortak diyalog.
Future<bool?> confirmDelete(BuildContext context, String title) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Etkinlik silinsin mi?'),
      content: Text('"$title" kalıcı olarak silinecek.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sil'),
        ),
      ],
    ),
  );
}

/// Hata nesnesini kullanıcıya gösterilecek metne çevirir.
String errorText(Object error) {
  if (error is ApiException) return error.message;

  final text = error.toString();
  if (text.contains('TimeoutException') ||
      text.contains('SocketException') ||
      text.contains('ClientException')) {
    return 'API bağlantısı kurulamadı.';
  }

  return text.replaceFirst('Exception: ', '');
}
