namespace Takvim.Api.DTOs.Announcements;

public record AnnouncementResponse(
    int Id,
    string Title,
    string Message,
    DateTime CreatedAtUtc,
    DateTime? ExpiresAtUtc,
    bool IsActive
);
