import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import '../services/event_service.dart';
import '../utils/date_utils.dart';
import 'event_form_screen.dart';

/// Seçilen günün etkinliklerini listeler; ekleme, düzenleme ve
/// silme işlemleri buradan yapılır.
class DayDetailScreen extends StatefulWidget {
  final DateTime selectedDate;
  final EventService? service;

  /// Oturum süresi dolduğunda çağrılır.
  final VoidCallback? onSessionExpired;

  const DayDetailScreen({
    super.key,
    required this.selectedDate,
    this.service,
    this.onSessionExpired,
  });

  @override
  State<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends State<DayDetailScreen> {
  static const mor = Color(0xFF6655D9);

  late final EventService service;

  List<CalendarEvent> events = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    service = widget.service ?? EventService();
    loadEvents();
  }

  Future<void> loadEvents() async {
    setState(() {
      loading = true;
      error = null;
    });

    final dayStart = TarihYardimci.gunBasi(widget.selectedDate);

    try {
      final result = await service.getEvents(
        from: dayStart,
        to: dayStart.add(const Duration(days: 1)),
      );

      if (!mounted) return;
      setState(() {
        events = result;
        loading = false;
      });
    } on SessionExpiredException {
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onSessionExpired?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = errorText(e);
      });
    }
  }

  Future<void> openForm([CalendarEvent? event]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EventFormScreen(
          event: event,
          initialDate: widget.selectedDate,
          service: service,
        ),
      ),
    );

    if (changed == true) {
      await loadEvents();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            event == null ? 'Etkinlik oluşturuldu.' : 'Etkinlik güncellendi.',
          ),
        ),
      );
    }
  }

  Future<bool> deleteEvent(CalendarEvent event) async {
    final confirmed = await confirmDelete(context, event.title);
    if (confirmed != true) return false;

    try {
      await service.delete(event.id!);
      if (!mounted) return true;

      setState(() => events.removeWhere((e) => e.id == event.id));

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Etkinlik silindi.')));
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorText(e))));
      return false;
    }
  }

  Widget header() {
    final date = widget.selectedDate;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8070ED), Color(0xFF4333A4)],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.wb_sunny_rounded,
            color: Color(0xFFFFD479),
            size: 32,
          ),
          const SizedBox(height: 16),
          const Text(
            'Seçtiğin gün',
            style: TextStyle(color: Color(0xFFEAE5FF), fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            TarihYardimci.tarih(date),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            TarihYardimci.gunler[date.weekday - 1],
            style: const TextStyle(color: Color(0xFFEAE5FF), fontSize: 17),
          ),
        ],
      ),
    );
  }

  Widget emptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              color: Color(0xFFF0EDFF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.event_note_rounded, color: mor, size: 42),
          ),
          const SizedBox(height: 18),
          const Text(
            'Henüz etkinlik yok',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Sağ alttaki düğmeyle bu güne yeni bir etkinlik ekleyebilirsin.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF88869B), height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget errorState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 40, color: Colors.red),
          const SizedBox(height: 12),
          Text(error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: loadEvents, child: const Text('Tekrar Dene')),
        ],
      ),
    );
  }

  Widget eventCard(CalendarEvent event) {
    final color = renkCoz(event.colorHex);

    return Dismissible(
      key: ValueKey(event.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => deleteEvent(event),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: Colors.red.shade400,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => openForm(event),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 5,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF29283C),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 14,
                            color: Color(0xFF746B9B),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              event.timeLabel(),
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF746B9B),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (event.location != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 14,
                              color: Color(0xFF746B9B),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                event.location!,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF746B9B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (event.description != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          event.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF88869B),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFB9B6CC),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Takvim+',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: loading ? null : () => openForm(),
        backgroundColor: mor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Etkinlik Ekle'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: loadEvents,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 96),
            children: [
              header(),
              const SizedBox(height: 26),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Günün Etkinlikleri',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF29283C),
                      ),
                    ),
                  ),
                  if (!loading && error == null)
                    Text(
                      '${events.length} etkinlik',
                      style: const TextStyle(color: Color(0xFF746B9B)),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (error != null)
                errorState()
              else if (events.isEmpty)
                emptyState()
              else
                for (final event in events) ...[
                  eventCard(event),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
