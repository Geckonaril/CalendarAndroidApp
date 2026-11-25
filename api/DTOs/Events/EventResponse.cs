namespace Takvim.Api.DTOs.Events;

public record EventResponse(
    int Id,
    string Title,
    string? Description,
    string? Location,
    DateTime StartAtUtc,
    DateTime EndAtUtc,
    bool IsAllDay,
    int CalendarId,
    string CalendarName,
    string CalendarColorHex,
    int? CategoryId,
    string? CategoryName,
    string? CategoryColorHex
);
