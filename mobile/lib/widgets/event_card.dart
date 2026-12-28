import 'package:flutter/material.dart';

import '../models/calendar_event.dart';
import '../theme/app_colors.dart';
import '../theme/category_icons.dart';
import '../theme/event_colors.dart';
import 'event_details.dart';

/// Listelerde (ay görünümünün altı ve ajanda) bir etkinlik satırı.
class EventCard extends StatelessWidget {
  final CalendarEvent event;

  /// Satırın ait olduğu gün; çok günlü etkinliklerde saat metnini belirler.
  final DateTime day;

  /// Bitmiş etkinlik soluk gösterilsin mi?
  final bool dimPast;

  const EventCard({
    super.key,
    required this.event,
    required this.day,
    this.dimPast = true,
  });

  @override
  Widget build(BuildContext context) {
    final tone = context.eventTone(event);
    final detail = [event.timeLabelOn(day), ?event.location].join(' · ');

    return Opacity(
      opacity: dimPast && event.isPast ? 0.62 : 1,
      child: Material(
        color: tone.container,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showEventDetails(context, event),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: tone.accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          event.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall?.copyWith(
                            color: tone.onContainer,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall?.copyWith(
                                  color: tone.onContainer.withValues(
                                    alpha: 0.82,
                                  ),
                                ),
                              ),
                            ),
                            if (event.isRecurring) ...[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.repeat_rounded,
                                size: 13,
                                semanticLabel: 'Tekrarlanıyor',
                                color: tone.onContainer.withValues(alpha: 0.7),
                              ),
                            ],
                            if (event.hasActiveReminder) ...[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.notifications_none_rounded,
                                size: 13,
                                semanticLabel: 'Hatırlatıcılı',
                                color: tone.onContainer.withValues(alpha: 0.7),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (event.categoryIconKey != null || event.isHoliday)
                  Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: Icon(
                      event.isHoliday
                          ? Icons.flag_rounded
                          : categoryIcon(event.categoryIconKey),
                      size: 19,
                      semanticLabel: event.categoryName,
                      color: tone.accent,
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
