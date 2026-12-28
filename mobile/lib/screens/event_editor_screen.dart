import 'dart:convert';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/calendar_event.dart';
import '../models/event_category.dart';
import '../models/recurrence_rule.dart';
import '../models/user_calendar.dart';
import '../services/api_client.dart';
import '../state/calendar_store.dart';
import '../theme/app_colors.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';
import '../utils/dates.dart';
import '../widgets/calendar_form.dart';
import '../widgets/category_form.dart';
import '../widgets/common.dart';
import '../widgets/event_actions.dart';
import '../widgets/recurrence_picker.dart';

/// Etkinlik oluşturma ve düzenleme ekranı.
/// Kaydedilirse etkinliğin son hâliyle, vazgeçilirse null ile kapanır.
class EventEditorScreen extends StatefulWidget {
  /// Düzenlenecek veya kopyalanacak etkinlik.
  final CalendarEvent? event;

  /// true ise [event] bilgileriyle yeni bir etkinlik oluşturulur.
  final bool isCopy;

  /// Yeni etkinliğin günü; saat kendiliğinden seçilir.
  final DateTime? initialDay;

  /// Yeni etkinliğin tam başlangıcı (saat ızgarasından).
  final DateTime? initialStart;

  const EventEditorScreen({
    super.key,
    this.event,
    this.isCopy = false,
    this.initialDay,
    this.initialStart,
  });

  bool get isNew => event == null || isCopy;

  @override
  State<EventEditorScreen> createState() => _EventEditorScreenState();
}

class _EventEditorScreenState extends State<EventEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final CalendarStore _store;

  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _description;

  late DateTime _start;
  late DateTime _end;
  late bool _isAllDay;
  late RecurrenceRule? _recurrence;
  late int? _calendarId;
  late int? _categoryId;
  late String? _colorHex;

  /// Kaydedilmemiş değişiklik olup olmadığını anlamak için ilk hâl.
  late final String _initialState;

  bool _isDirty = false;
  bool _isSaving = false;

  /// Kullanıcı tekrar kuralını kendisi değiştirdi mi? (Başlangıç günü
  /// değişince kuralın kendiliğinden kayması buna dahil değildir.)
  bool _isRecurrenceEdited = false;

  @override
  void initState() {
    super.initState();

    final scope = AppScope.of(context);
    _store = scope.store;

    final event = widget.event;

    _title = TextEditingController(text: event?.title);
    _location = TextEditingController(text: event?.location);
    _description = TextEditingController(text: event?.description);

    _start = event?.start ?? widget.initialStart ?? _suggestStart();
    _end =
        event?.end ??
        _start.add(Duration(minutes: scope.settings.defaultDuration));
    _isAllDay = event?.isAllDay ?? false;
    _recurrence = event?.recurrence;
    _calendarId = event?.calendarId ?? _store.defaultCalendar?.id;
    _categoryId = event?.categoryId;
    _colorHex = event?.colorHex;

    _initialState = _describeState();

    for (final controller in [_title, _location, _description]) {
      controller.addListener(_checkDirty);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  /// Bugün için bir sonraki tam saat, diğer günler için 09:00.
  DateTime _suggestStart() {
    final now = DateTime.now();
    final day = widget.initialDay ?? now;
    final hour = Dates.isToday(day) ? (now.hour + 1).clamp(0, 23) : 9;

    return DateTime(day.year, day.month, day.day, hour);
  }

  // ---------------------------------------------------------------
  // Form durumu

  CalendarEvent _buildEvent() {
    String? textOf(TextEditingController controller) {
      final text = controller.text.trim();
      return text.isEmpty ? null : text;
    }

    return CalendarEvent(
      id: widget.isNew ? null : widget.event!.id,
      title: _title.text.trim(),
      location: textOf(_location),
      description: textOf(_description),
      start: _isAllDay ? Dates.dateOnly(_start) : _start,
      end: _isAllDay ? DateTime(_end.year, _end.month, _end.day, 23, 59) : _end,
      isAllDay: _isAllDay,
      colorHex: _colorHex,
      calendarId: _calendarId,
      categoryId: _categoryId,
      recurrence: _recurrence,
      occurrenceDate: widget.isNew ? null : widget.event!.occurrenceDate,
    );
  }

  String _describeState() => jsonEncode(_buildEvent().toRequestJson());

  void _checkDirty() {
    final isDirty = _describeState() != _initialState;
    if (isDirty != _isDirty) setState(() => _isDirty = isDirty);
  }

  void _update(VoidCallback change) {
    setState(change);
    _checkDirty();
  }

  bool get _isRangeValid => _isAllDay
      ? !Dates.dateOnly(_end).isBefore(Dates.dateOnly(_start))
      : !_end.isBefore(_start);

  UserCalendar? get _calendar => _store.calendars
      .where((calendar) => calendar.id == _calendarId)
      .firstOrNull;

  EventCategory? get _category => _store.categories
      .where((category) => category.id == _categoryId)
      .firstOrNull;

  /// Özel renk seçilmediğinde kullanılacak renk.
  String? get _inheritedColorHex => _category?.colorHex ?? _calendar?.colorHex;

  // ---------------------------------------------------------------
  // Tarih, saat ve tekrar

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _start : _end;

    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked == null) return;

    final value = DateTime(
      picked.year,
      picked.month,
      picked.day,
      current.hour,
      current.minute,
    );
    _update(() => isStart ? _moveStart(value) : _end = value);
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _start : _end;

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null) return;

    final value = DateTime(
      current.year,
      current.month,
      current.day,
      picked.hour,
      picked.minute,
    );
    _update(() => isStart ? _moveStart(value) : _end = value);
  }

  /// Başlangıç değişince etkinliğin süresi korunur.
  void _moveStart(DateTime value) {
    final days = Dates.daysBetween(_start, value);
    final duration = _end.difference(_start);

    _recurrence = _recurrence?.moveStart(_start, value);

    final until = _recurrence?.until;
    if (until != null && until.isBefore(Dates.dateOnly(value))) {
      _recurrence = _recurrence!.copyWith(until: () => Dates.dateOnly(value));
    }

    _end = _isAllDay || duration.isNegative
        ? Dates.addDays(_end, days)
        : value.add(duration);
    _start = value;
  }

  void _setAllDay(bool value) => _update(() {
    _isAllDay = value;

    // Tüm gün etkinliğinden dönünce gece yarısı yerine makul bir saat.
    if (!value && _start.hour == 0 && _end.hour == 23) {
      final duration = AppScope.of(context).settings.defaultDuration;
      _start = DateTime(_start.year, _start.month, _start.day, 9);
      _end = DateTime(_end.year, _end.month, _end.day, 9, duration);
    }
  });

  Future<void> _pickRecurrence() async {
    FocusScope.of(context).unfocus();

    final result = await showRecurrencePicker(
      context,
      start: _start,
      current: _recurrence,
    );
    if (result != null) _editRecurrence(result.rule);
  }

  void _editRecurrence(RecurrenceRule? rule) => _update(() {
    _isRecurrenceEdited = _isRecurrenceEdited || rule != _recurrence;
    _recurrence = rule;
  });

  Future<void> _pickRecurrenceEnd() async {
    final firstDate = Dates.dateOnly(_start);

    final picked = await showDatePicker(
      context: context,
      helpText: 'Son tekrar günü',
      initialDate: _recurrence!.until ?? Dates.addDays(firstDate, 90),
      firstDate: firstDate,
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null) _setRecurrenceEnd(picked);
  }

  void _setRecurrenceEnd(DateTime? until) =>
      _editRecurrence(_recurrence!.copyWith(until: () => until));

  // ---------------------------------------------------------------
  // Takvim ve kategori

  Future<void> _pickCalendar() async {
    FocusScope.of(context).unfocus();

    final selected = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => _CalendarPicker(selectedId: _calendarId),
    );
    if (selected != null) _update(() => _calendarId = selected);
  }

  Future<void> _createCategory() async {
    final created = await showCategoryForm(context);
    if (created != null) _update(() => _categoryId = created.id);
  }

  // ---------------------------------------------------------------
  // Kaydetme ve çıkış

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || !_isRangeValid) return;

    FocusScope.of(context).unfocus();

    final original = widget.isNew ? null : widget.event;
    final event = _buildEvent();
    var scope = EventScope.all;

    if (original != null && original.isRecurring) {
      final selected = await askEventScope(
        context,
        title: 'Tekrarlayan etkinliği değiştir',
        // Tekrar kuralı tek bir etkinlik için değiştirilemez.
        allowSingle: !_isRecurrenceEdited,
      );
      if (selected == null || !mounted) return;
      scope = selected;
    }

    setState(() => _isSaving = true);

    try {
      final saved = await _store.saveEvent(
        event,
        original: original,
        scope: scope,
      );
      if (!mounted) return;

      _showSavedMessage(saved);
      Navigator.of(context).pop(saved);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (error is! SessionExpiredException) {
        showMessage(context, error.message);
      }
    }
  }

  /// Etkinlik gizli bir takvime kaydedildiyse neden görünmediğini
  /// açıklar ve takvimi göstermeyi önerir.
  void _showSavedMessage(CalendarEvent saved) {
    final calendar = _calendar;

    if (calendar == null || calendar.isVisible) {
      showMessage(
        context,
        widget.isNew ? 'Etkinlik oluşturuldu' : 'Değişiklikler kaydedildi',
      );
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Kaydedildi, ancak “${calendar.name}” takvimi gizli.'),
          persist: false,
          action: SnackBarAction(
            label: 'Göster',
            onPressed: () => _store.toggleCalendar(calendar).ignore(),
          ),
        ),
      );
  }

  Future<void> _confirmDiscard() async {
    final discard = await confirm(
      context,
      title: 'Değişiklikler silinsin mi?',
      message: 'Yaptığın değişiklikler kaydedilmedi.',
      action: 'Sil ve çık',
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDirty || _isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: const CloseButton(),
          title: Text(widget.isNew ? 'Yeni etkinlik' : 'Etkinliği düzenle'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SizedBox(
                height: 40,
                child: SubmitButton(
                  label: 'Kaydet',
                  isBusy: _isSaving,
                  onPressed: _save,
                ),
              ),
            ),
          ],
        ),
        body: ListenableBuilder(
          listenable: _store,
          builder: (context, _) => Form(
            key: _formKey,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              children: [
                _buildTitle(),
                const SizedBox(height: 12),
                _buildSchedule(),
                const SizedBox(height: 12),
                _buildOrganization(),
                const SizedBox(height: 12),
                _buildDetails(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitle() {
    final tone = context.toneOf(_colorHex ?? _inheritedColorHex);

    return Card(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 6,
              color: tone.accent,
            ),
            Expanded(
              child: TextFormField(
                controller: _title,
                autofocus: widget.isNew && !widget.isCopy,
                maxLength: 200,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                style: context.text.titleLarge,
                decoration: _plainDecoration('Başlık ekle').copyWith(
                  hintStyle: context.text.titleLarge?.copyWith(
                    color: context.colors.faint,
                  ),
                  contentPadding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                ),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Etkinliğe bir başlık ver.'
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSchedule() {
    final recurrence = _recurrence;

    return GroupCard(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.schedule_rounded),
          title: const Text('Tüm gün'),
          value: _isAllDay,
          onChanged: _setAllDay,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DateTimeRow(
                label: 'Başlangıç',
                value: _start,
                showTime: !_isAllDay,
                onDateTap: () => _pickDate(isStart: true),
                onTimeTap: () => _pickTime(isStart: true),
              ),
              const SizedBox(height: 8),
              _DateTimeRow(
                label: 'Bitiş',
                value: _end,
                showTime: !_isAllDay,
                isInvalid: !_isRangeValid,
                onDateTap: () => _pickDate(isStart: false),
                onTimeTap: () => _pickTime(isStart: false),
              ),
              if (!_isRangeValid)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Bitiş, başlangıçtan önce olamaz.',
                    style: context.text.bodySmall?.copyWith(
                      color: context.scheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        ListTile(
          leading: const Icon(Icons.repeat_rounded),
          title: Text(
            recurrence?.copyWith(until: () => null).describe(_start) ??
                'Tekrarlanmaz',
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: context.colors.faint,
          ),
          onTap: _pickRecurrence,
        ),
        if (recurrence != null)
          ListTile(
            leading: const Icon(Icons.event_busy_outlined),
            title: Text(
              recurrence.until == null
                  ? 'Süresiz tekrarlanır'
                  : 'Bitiş: ${Dates.medium(recurrence.until!)}',
            ),
            trailing: recurrence.until == null
                ? Icon(Icons.chevron_right_rounded, color: context.colors.faint)
                : IconButton(
                    tooltip: 'Bitiş tarihini kaldır',
                    onPressed: () => _setRecurrenceEnd(null),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
            onTap: _pickRecurrenceEnd,
          ),
      ],
    );
  }

  Widget _buildOrganization() {
    final calendar = _calendar;

    return GroupCard(
      children: [
        ListTile(
          leading: SizedBox.square(
            dimension: 24,
            child: Center(child: ColorDot(calendar?.colorHex, size: 16)),
          ),
          title: Text(calendar?.name ?? 'Takvim'),
          subtitle: const Text('Takvim'),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: context.colors.faint,
          ),
          onTap: _pickCalendar,
        ),
        _LabeledStrip(
          icon: Icons.sell_outlined,
          label: 'Kategori',
          height: 38,
          children: [
            for (final category in _store.categories)
              _CategoryChip(
                category: category,
                isSelected: category.id == _categoryId,
                // Seçili kategoriye tekrar dokunmak seçimi kaldırır.
                onTap: () => _update(
                  () => _categoryId = category.id == _categoryId
                      ? null
                      : category.id,
                ),
              ),
            ActionChip(
              avatar: Icon(
                Icons.add_rounded,
                size: 18,
                color: context.colors.muted,
              ),
              label: const Text('Yeni'),
              labelStyle: context.text.labelLarge?.copyWith(
                fontSize: 13.5,
                color: context.colors.muted,
              ),
              backgroundColor: Colors.transparent,
              side: BorderSide(color: context.colors.line),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onPressed: _createCategory,
            ),
          ],
        ),
        _LabeledStrip(
          icon: Icons.palette_outlined,
          label: 'Renk',
          height: 40,
          spacing: 2,
          children: [
            _InheritedColorButton(
              hex: _inheritedColorHex,
              isSelected: _colorHex == null,
              onTap: () => _update(() => _colorHex = null),
            ),
            for (final option in colorOptions)
              SizedBox(
                width: 40,
                child: ColorSwatchButton(
                  name: option.name,
                  hex: option.hex,
                  selected:
                      option.hex.toUpperCase() == _colorHex?.toUpperCase(),
                  onTap: () => _update(() => _colorHex = option.hex),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDetails() => GroupCard(
    children: [
      _IconField(
        icon: Icons.place_outlined,
        child: TextFormField(
          controller: _location,
          maxLength: 250,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: _plainDecoration('Konum ekle'),
        ),
      ),
      _IconField(
        icon: Icons.notes_rounded,
        child: TextFormField(
          controller: _description,
          maxLength: 2000,
          minLines: 2,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: _plainDecoration('Açıklama ekle'),
        ),
      ),
    ],
  );

  /// Kartın içinde çerçevesiz duran metin alanı.
  InputDecoration _plainDecoration(String hint) => InputDecoration(
    hintText: hint,
    counterText: '',
    filled: false,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
  );
}

/// Simgesi ilk satırla hizalı duran metin alanı.
class _IconField extends StatelessWidget {
  final IconData icon;
  final Widget child;

  const _IconField({required this.icon, required this.child});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 16, top: 16),
        child: Icon(icon, color: context.colors.muted),
      ),
      Expanded(child: child),
    ],
  );
}

/// Başlangıç veya bitiş: tarih ve saat düğmeleri.
class _DateTimeRow extends StatelessWidget {
  final String label;
  final DateTime value;
  final bool showTime;
  final bool isInvalid;
  final VoidCallback onDateTap;
  final VoidCallback onTimeTap;

  const _DateTimeRow({
    required this.label,
    required this.value,
    required this.showTime,
    this.isInvalid = false,
    required this.onDateTap,
    required this.onTimeTap,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 76,
        child: Text(
          label,
          style: context.text.bodyMedium?.copyWith(color: context.colors.muted),
        ),
      ),
      Expanded(
        child: _PickerButton(
          text: Dates.mediumWithWeekday(value),
          semanticLabel: '$label tarihi, ${Dates.full(value)}',
          isInvalid: isInvalid,
          onTap: onDateTap,
        ),
      ),
      if (showTime) ...[
        const SizedBox(width: 8),
        _PickerButton(
          text: Dates.time(value),
          semanticLabel: '$label saati, ${Dates.time(value)}',
          isInvalid: isInvalid,
          onTap: onTimeTap,
        ),
      ],
    ],
  );
}

class _PickerButton extends StatelessWidget {
  final String text;
  final String semanticLabel;
  final bool isInvalid;
  final VoidCallback onTap;

  const _PickerButton({
    required this.text,
    required this.semanticLabel,
    required this.isInvalid,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semanticLabel,
    excludeSemantics: true,
    child: Material(
      color: context.colors.raised,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.titleSmall?.copyWith(
              fontSize: 14.5,
              color: isInvalid ? context.scheme.error : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Simge ve başlığın altında yatay kaydırılan seçenekler.
class _LabeledStrip extends StatelessWidget {
  final IconData icon;
  final String label;
  final double height;
  final double spacing;
  final List<Widget> children;

  const _LabeledStrip({
    required this.icon,
    required this.label,
    required this.height,
    this.spacing = 8,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(icon, color: context.colors.muted),
              const SizedBox(width: 16),
              Text(label, style: context.text.bodyLarge),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: children.length,
            separatorBuilder: (_, _) => SizedBox(width: spacing),
            itemBuilder: (_, index) => children[index],
          ),
        ),
      ],
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  final EventCategory category;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.category,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.toneOf(category.colorHex);
    final foreground = isSelected ? tone.onAccent : tone.onContainer;

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? tone.accent : tone.container,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  categoryIcon(category.iconKey),
                  size: 17,
                  color: isSelected ? tone.onAccent : tone.accent,
                ),
                const SizedBox(width: 7),
                Text(
                  category.name,
                  style: context.text.labelLarge?.copyWith(
                    fontSize: 13.5,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Özel renk yerine kategori veya takvim rengini kullanma seçeneği.
class _InheritedColorButton extends StatelessWidget {
  final String? hex;
  final bool isSelected;
  final VoidCallback onTap;

  const _InheritedColorButton({
    required this.hex,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.toneOf(hex);

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: isSelected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: isSelected ? tone.container : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? tone.accent : context.colors.line,
                width: isSelected ? 1.6 : 1,
              ),
            ),
            child: Text(
              'Otomatik',
              style: context.text.labelLarge?.copyWith(
                fontSize: 13.5,
                color: isSelected ? tone.onContainer : context.colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarPicker extends StatelessWidget {
  final int? selectedId;

  const _CalendarPicker({required this.selectedId});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;

    return SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                child: Text('Takvim seç', style: context.text.titleLarge),
              ),
              for (final calendar in store.calendars)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  leading: ColorDot(calendar.colorHex, size: 16),
                  title: Text(calendar.name),
                  subtitle: calendar.isVisible
                      ? null
                      : const Text('Şu anda gizli'),
                  trailing: calendar.id == selectedId
                      ? Icon(Icons.check_rounded, color: context.scheme.primary)
                      : null,
                  onTap: () => Navigator.pop(context, calendar.id),
                ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 22),
                leading: const Icon(Icons.add_rounded),
                horizontalTitleGap: 12,
                title: const Text('Yeni takvim'),
                onTap: () => showCalendarForm(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
