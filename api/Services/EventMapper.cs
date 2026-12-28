using Takvim.Api.DTOs.Events;
using Takvim.Api.DTOs.Reminders;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>Etkinlik kayıtlarını API yanıtlarına çevirir.</summary>
public class EventMapper
{
    private readonly RecurrenceService _recurrence;

    public EventMapper(RecurrenceService recurrence)
    {
        _recurrence = recurrence;
    }

    /// <summary>
    /// Takvimi, kategorisi ve hatırlatıcılarıyla yüklenmiş etkinliği
    /// çevirir. <paramref name="occurrence"/> verilmezse serinin
    /// ilk tekrarı kullanılır.
    /// </summary>
    public EventResponse ToResponse(
        CalendarEvent item,
        Occurrence? occurrence = null)
    {
        var date = occurrence?.Date
            ?? _recurrence.LocalDate(item.StartAtUtc);

        return new EventResponse(
            item.Id,
            item.Title,
            item.Description,
            item.Location,
            occurrence?.StartAtUtc ?? item.StartAtUtc,
            occurrence?.EndAtUtc ?? item.EndAtUtc,
            item.IsAllDay,
            item.ColorHex,
            item.CalendarId,
            item.Calendar.Name,
            item.Calendar.ColorHex,
            item.CategoryId,
            item.Category?.Name,
            item.Category?.ColorHex,
            item.Category?.IconKey,
            ToDto(item.Recurrence),
            item.Recurrence is null ? null : date,
            item.Reminders
                .OrderBy(x => x.MinutesBefore)
                .Select(ToResponse)
                .ToList());
    }

    public static ReminderResponse ToResponse(Reminder reminder) =>
        new(reminder.Id,
            reminder.EventId,
            reminder.MinutesBefore,
            reminder.IsEnabled);

    private static RecurrenceDto? ToDto(RecurrenceRule? rule)
    {
        if (rule is null)
            return null;

        return new RecurrenceDto
        {
            Frequency = rule.Frequency,
            Interval = rule.Interval,
            Weekdays = Enumerable.Range(1, 7)
                .Where(day => (rule.WeekdayMask & (1 << (day - 1))) != 0)
                .ToList(),
            Until = rule.Until
        };
    }
}
