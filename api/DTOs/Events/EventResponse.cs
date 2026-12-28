using Takvim.Api.DTOs.Reminders;

namespace Takvim.Api.DTOs.Events;

/// <summary>
/// Takvimde gösterilecek tek bir etkinlik. Tekrarlayan seriler,
/// istenen aralıktaki her tekrar için ayrı kayıt olarak döner;
/// bu kayıtların Id'si aynı, OccurrenceDate'i farklıdır.
/// </summary>
public record EventResponse(
    int Id,
    string Title,
    string? Description,
    string? Location,
    DateTime StartAtUtc,
    DateTime EndAtUtc,
    bool IsAllDay,
    string? ColorHex,
    int CalendarId,
    string CalendarName,
    string CalendarColorHex,
    int? CategoryId,
    string? CategoryName,
    string? CategoryColorHex,
    string? CategoryIconKey,
    RecurrenceDto? Recurrence,
    DateOnly? OccurrenceDate,
    List<ReminderResponse> Reminders
);
