namespace Takvim.Api.DTOs.Calendars;

public record CalendarResponse(
    int Id,
    string Name,
    string? Description,
    string ColorHex,
    bool IsVisible,
    bool IsDefault,
    int EventCount
);
