using Takvim.Api.Models;

namespace Takvim.Api.DTOs.Auth;

/// <summary>Oturumdaki kullanıcının bilgileri.</summary>
public record UserResponse(
    int UserId,
    string Name,
    string Email,
    string Role
)
{
    public static UserResponse From(AppUser user) =>
        new(user.Id, user.Name, user.Email, user.Role);
}
