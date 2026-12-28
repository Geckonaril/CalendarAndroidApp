using System.Security.Claims;

namespace Takvim.Api.Infrastructure;

public static class ClaimsPrincipalExtensions
{
    /// <summary>JWT içindeki kullanıcı kimliğini okur.</summary>
    public static int GetUserId(this ClaimsPrincipal user)
    {
        var value = user.FindFirstValue(ClaimTypes.NameIdentifier);

        return int.TryParse(value, out var id)
            ? id
            : throw new UnauthorizedAccessException(
                "Kullanıcı kimliği token içinde bulunamadı.");
    }
}
