namespace Takvim.Api.DTOs.Admin;

/// <summary>Yönetim ekranındaki özet sayılar.</summary>
public record AdminStatsResponse(
    int UserCount,
    int AdminCount,
    int SuspendedCount,
    int NewUserCount,
    int CalendarCount,
    int EventCount,
    int SystemCategoryCount,
    int ActiveAnnouncementCount
);
