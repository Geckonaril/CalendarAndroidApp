import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import '../theme/app_colors.dart';
import '../theme/event_colors.dart';
import '../utils/dates.dart';

/// Saat çizgileri, gün ayırıcıları ve hafta sonu zemini.
class TimeGridPainter extends CustomPainter {
  final List<DateTime> days;
  final double hourHeight;
  final double topPadding;
  final Color lineColor;
  final Color weekendColor;

  const TimeGridPainter({
    required this.days,
    required this.hourHeight,
    required this.topPadding,
    required this.lineColor,
    required this.weekendColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final columnWidth = size.width / days.length;
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 1;

    if (days.length > 1) {
      final weekend = Paint()..color = weekendColor;

      for (final (column, day) in days.indexed) {
        if (Dates.isWeekend(day)) {
          canvas.drawRect(
            Rect.fromLTWH(column * columnWidth, 0, columnWidth, size.height),
            weekend,
          );
        }
      }
    }

    for (var hour = 0; hour <= 24; hour++) {
      final y = topPadding + hour * hourHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }

    final bottom = topPadding + 24 * hourHeight;
    for (var column = 0; column < days.length; column++) {
      final x = column * columnWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, bottom), line);
    }
  }

  @override
  bool shouldRepaint(TimeGridPainter oldDelegate) =>
      oldDelegate.days.first != days.first ||
      oldDelegate.days.length != days.length ||
      oldDelegate.hourHeight != hourHeight ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.weekendColor != weekendColor;
}

/// Izgaranın solundaki saatler ve bugün görünüyorsa şu anki saat.
class HourGutter extends StatelessWidget {
  final double hourHeight;
  final double topPadding;

  /// Bugün ekranda değilse null.
  final DateTime? now;

  const HourGutter({
    super.key,
    required this.hourHeight,
    required this.topPadding,
    required this.now,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.infinite,
      painter: _HourGutterPainter(
        hourHeight: hourHeight,
        topPadding: topPadding,
        nowMinute: now == null ? null : now!.hour * 60 + now!.minute,
        textColor: context.colors.muted,
        nowColor: context.colors.now,
      ),
    ),
  );
}

class _HourGutterPainter extends CustomPainter {
  final double hourHeight;
  final double topPadding;
  final int? nowMinute;
  final Color textColor;
  final Color nowColor;

  const _HourGutterPainter({
    required this.hourHeight,
    required this.topPadding,
    required this.nowMinute,
    required this.textColor,
    required this.nowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final now = nowMinute;

    for (var hour = 0; hour < 24; hour++) {
      final minute = hour * 60;

      // Şu anki saatle üst üste binen yazı atlanır.
      final distance = now == null
          ? double.infinity
          : (minute - now).abs() / 60 * hourHeight;
      if (distance < 13) continue;

      _drawTime(canvas, size, minute, textColor, FontWeight.w500);
    }

    if (now != null) _drawTime(canvas, size, now, nowColor, FontWeight.w700);
  }

  void _drawTime(
    Canvas canvas,
    Size size,
    int minute,
    Color color,
    FontWeight weight,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: Dates.minutesToTime(minute),
        style: TextStyle(
          fontSize: 11,
          height: 1,
          color: color,
          fontWeight: weight,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    painter.paint(
      canvas,
      Offset(
        size.width - painter.width - 9,
        topPadding + minute / 60 * hourHeight - painter.height / 2,
      ),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(_HourGutterPainter oldDelegate) =>
      oldDelegate.hourHeight != hourHeight ||
      oldDelegate.nowMinute != nowMinute ||
      oldDelegate.textColor != textColor;
}

/// Bugünün sütununda şu anı gösteren çizgi.
class NowLine extends StatelessWidget {
  final int column;
  final int columnCount;

  const NowLine({super.key, required this.column, required this.columnCount});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _NowLinePainter(
        column: column,
        columnCount: columnCount,
        color: context.colors.now,
      ),
    ),
  );
}

class _NowLinePainter extends CustomPainter {
  final int column;
  final int columnCount;
  final Color color;

  const _NowLinePainter({
    required this.column,
    required this.columnCount,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final width = size.width / columnCount;
    final left = column * width;

    canvas
      ..drawLine(
        Offset(left, y),
        Offset(left + width, y),
        Paint()
          ..color = color
          ..strokeWidth = 2,
      )
      ..drawCircle(
        Offset(left + (column == 0 ? 1 : 0), y),
        4.5,
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_NowLinePainter oldDelegate) =>
      oldDelegate.column != column ||
      oldDelegate.columnCount != columnCount ||
      oldDelegate.color != color;
}

/// Bundan dar kutularda küçük yazı kullanılır ve saat yazılmaz.
const _narrowWidth = 84.0;

/// Hafta görünümünde çakışan etkinlikler bundan da dar kalır. Kelimeler
/// harf harf bölünmesin diye her biri kendi satırında kırpılır.
const _tightWidth = 40.0;

/// Saat ızgarasındaki etkinlik kutusu. Yazı, kutunun
/// yüksekliğine sığan satır sayısıyla sınırlanır.
class TimedEventBlock extends StatelessWidget {
  final CalendarEvent event;
  final double width;
  final double height;

  /// Sürüklenirken gölgeli ve belirgin çizilir.
  final bool isFloating;

  const TimedEventBlock({
    super.key,
    required this.event,
    required this.width,
    required this.height,
    this.isFloating = false,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.eventTone(event);
    final isNarrow = width < _narrowWidth;
    final isTight = width < _tightWidth;
    final isShort = height < 30;
    final fontSize = isNarrow ? 10.5 : (isShort ? 11.0 : 13.0);
    final padding = isShort ? 2.0 : 4.0;

    final lineHeight = MediaQuery.textScalerOf(context).scale(fontSize) * 1.22;
    final maxLines = ((height - 2 * padding) / lineHeight).floor();

    final time = '${Dates.time(event.start)} – ${Dates.time(event.end)}';
    final showTime = isFloating || (!isNarrow && maxLines >= 2);

    return Semantics(
      button: true,
      label: '${event.title}, $time',
      excludeSemantics: true,
      child: Opacity(
        opacity: event.isPast && !isFloating ? 0.62 : 1,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: tone.container,
            borderRadius: BorderRadius.circular(isNarrow ? 6 : 9),
            boxShadow: isFloating
                ? [
                    BoxShadow(
                      color: context.colors.shadow,
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          foregroundDecoration: isFloating
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(isNarrow ? 6 : 9),
                  border: Border.all(color: tone.accent, width: 1.6),
                )
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: isNarrow ? 3 : 4, color: tone.accent),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    isNarrow ? 3 : 7,
                    padding,
                    isNarrow ? 1 : 5,
                    0,
                  ),
                  child: maxLines < 1
                      ? null
                      : Text.rich(
                          TextSpan(
                            children: [
                              if (isFloating && isNarrow)
                                TextSpan(text: '${Dates.time(event.start)}\n'),
                              TextSpan(
                                text: isTight
                                    ? event.title.replaceAll(' ', '\n')
                                    : event.title,
                              ),
                              if (showTime && !isNarrow)
                                TextSpan(
                                  text: '\n$time',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              if (!isNarrow && event.location != null)
                                TextSpan(
                                  text: '\n${event.location}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                            ],
                          ),
                          softWrap: !isTight,
                          maxLines: maxLines,
                          overflow: isNarrow
                              ? TextOverflow.clip
                              : TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: fontSize,
                            height: 1.22,
                            fontWeight: FontWeight.w600,
                            color: tone.onContainer,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Boş saate dokununca beliren taslak; dokununca form açılır.
class DraftBlock extends StatelessWidget {
  final DateTime start;
  final double width;
  final VoidCallback onTap;

  const DraftBlock({
    super.key,
    required this.start,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = context.scheme.primary;
    final isNarrow = width < _narrowWidth;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1),
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Material(
        color: Color.alphaBlend(
          color.withValues(alpha: 0.12),
          context.colors.sheet,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(isNarrow ? 6 : 10),
          side: BorderSide(color: color, width: 1.6),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(
            button: true,
            label: 'Saat ${Dates.time(start)} için yeni etkinlik ekle',
            excludeSemantics: true,
            child: Center(
              child: isNarrow
                  ? Icon(Icons.add_rounded, size: 20, color: color)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 18, color: color),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${Dates.time(start)} · Yeni etkinlik',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelMedium?.copyWith(
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
