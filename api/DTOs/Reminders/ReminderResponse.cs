namespace Takvim.Api.DTOs.Reminders;

/// <summary>Bir etkinliğe ait hatırlatıcı kaydı.</summary>
public record ReminderResponse(
    int Id,
    int EventId,
    int MinutesBefore,
    bool IsEnabled
);
