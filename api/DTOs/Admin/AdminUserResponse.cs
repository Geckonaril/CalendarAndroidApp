namespace Takvim.Api.DTOs.Admin;

/// <summary>
/// Yöneticinin gördüğü kullanıcı bilgisi. Etkinliklerin içeriği
/// kişisel olduğu için yalnızca sayıları yer alır.
/// </summary>
public record AdminUserResponse(
    int Id,
    string Name,
    string Email,
    string Role,
    bool IsActive,
    DateTime CreatedAtUtc,
    DateTime? LastLoginAtUtc,
    int CalendarCount,
    int EventCount
);
