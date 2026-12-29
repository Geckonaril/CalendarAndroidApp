using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>
/// İlk yöneticiyi belirler. "Admin:Email" ayarındaki hesap kayıtlıysa
/// API açılırken yönetici yapılır; sonraki yöneticiler uygulamadan atanır.
/// </summary>
public static class AdminBootstrap
{
    public static async Task RunAsync(
        AppDbContext db,
        IConfiguration config,
        ILogger logger)
    {
        var email = config["Admin:Email"]?.Trim().ToLowerInvariant();

        if (string.IsNullOrEmpty(email))
            return;

        var promoted = await db.Users
            .Where(x => x.Email == email && x.Role != UserRoles.Admin)
            .ExecuteUpdateAsync(s =>
                s.SetProperty(x => x.Role, UserRoles.Admin));

        if (promoted > 0)
            logger.LogInformation(
                "Admin:Email ayarındaki hesap yönetici yapıldı.");
    }
}
