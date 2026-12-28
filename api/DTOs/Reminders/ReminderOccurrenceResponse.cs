using Takvim.Api.DTOs.Events;

namespace Takvim.Api.DTOs.Reminders;

/// <summary>
/// Hatırlatıcının belirli bir anda gerçekleşecek hâli. Tekrarlayan
/// etkinliklerde her tekrar için ayrı kayıt döner.
/// </summary>
public record ReminderOccurrenceResponse(
    int ReminderId,
    int MinutesBefore,
    bool IsEnabled,
    DateTime RemindAtUtc,
    EventResponse Event
);
