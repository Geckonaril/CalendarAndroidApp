import 'package:flutter/material.dart';

import '../utils/dates.dart';

/// Ana ekrandaki takvim görünümleri.
enum CalendarViewType {
  month('Ay', Icons.calendar_view_month_rounded),
  week('Hafta', Icons.calendar_view_week_rounded),
  threeDays('3 Gün', Icons.view_column_rounded),
  day('Gün', Icons.calendar_view_day_rounded),
  agenda('Ajanda', Icons.view_agenda_rounded);

  const CalendarViewType(this.label, this.icon);

  final String label;
  final IconData icon;

  /// Saat ızgarasında yan yana gösterilen gün sayısı.
  int get dayCount => switch (this) {
    week => 7,
    threeDays => 3,
    _ => 1,
  };
}

/// Hangi görünümün ve hangi günün gösterildiğini tutar.
/// Tüm görünümler aynı güne odaklanır; görünüm değişince gün korunur.
class CalendarViewController extends ChangeNotifier {
  CalendarViewType _type;
  CalendarViewType? _previousType;
  DateTime _focusedDay = Dates.today();
  int _jumpCount = 0;

  /// Saat ızgarasının yakınlaştırması ve kaydırma konumu;
  /// gün, 3 gün ve hafta görünümleri arasında ortaktır.
  double hourHeight = 60;
  double? gridOffset;

  CalendarViewController(this._type);

  CalendarViewType get type => _type;

  DateTime get focusedDay => _focusedDay;

  /// Her programlı geçişte artar. Görünümler bu değer değiştiğinde
  /// sayfalarını odaklanan güne götürür.
  int get jumpCount => _jumpCount;

  /// Bir günün üstüne dokunularak gün görünümüne girildiyse true.
  /// Geri hareketi bu durumda önceki görünüme döner.
  bool get canGoBack => _previousType != null;

  void goBack() {
    final previous = _previousType;
    if (previous == null) return;

    _previousType = null;
    _type = previous;
    notifyListeners();
  }

  void changeType(CalendarViewType type) {
    _previousType = null;
    if (type == _type) return;
    _type = type;
    notifyListeners();
  }

  /// Kullanıcı görünümü kaydırdığında odaklanan günü günceller.
  void focus(DateTime day) {
    final date = Dates.dateOnly(day);
    if (date == _focusedDay) return;
    _focusedDay = date;
    notifyListeners();
  }

  /// Görünümü verilen güne götürür ("Bugün" düğmesi, tarih seçici).
  void jumpTo(DateTime day, {CalendarViewType? type}) {
    _focusedDay = Dates.dateOnly(day);

    if (type != null && type != _type) {
      _previousType = _type;
      _type = type;
    }

    _jumpCount++;
    notifyListeners();
  }
}
