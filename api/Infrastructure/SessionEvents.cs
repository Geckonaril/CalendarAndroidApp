using System.Security.Claims;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;

namespace Takvim.Api.Infrastructure;

/// <summary>
/// JWT doğrulamasını veritabanındaki güncel hesapla tamamlar.
///
/// Token iki saat geçerlidir ve içindeki rol, verildiği ana aittir.
/// Burada hesabın hâlâ var ve açık olduğu denetlenir, rol güncellenir;
/// böylece yetkisi alınan veya askıya alınan kullanıcının erişimi
/// token süresinin dolması beklenmeden kesilir.
/// </summary>
public class SessionEvents : JwtBearerEvents
{
    private const string SessionExpired =
        "Oturum süresi doldu. Lütfen yeniden giriş yapın.";

    private const string AccountMissing =
        "Hesap bulunamadı. Lütfen yeniden giriş yapın.";

    public const string AccountSuspended =
        "Hesabınız askıya alındı. Yöneticinizle iletişime geçin.";

    private const string AdminRequired =
        "Bu işlem için yönetici yetkisi gerekiyor.";

    private readonly AppDbContext _db;

    public SessionEvents(AppDbContext db)
    {
        _db = db;
    }

    /// <summary>İstemciye gösterilecek nedeni taşıyan ret.</summary>
    private sealed class RejectedSessionException(string message)
        : Exception(message);

    public override async Task TokenValidated(TokenValidatedContext context)
    {
        if (context.Principal?.Identity is not ClaimsIdentity identity ||
            !int.TryParse(
                identity.FindFirst(ClaimTypes.NameIdentifier)?.Value,
                out var userId))
        {
            context.Fail(new RejectedSessionException(SessionExpired));
            return;
        }

        var account = await _db.Users
            .Where(x => x.Id == userId)
            .Select(x => new { x.Role, x.IsActive })
            .FirstOrDefaultAsync(context.HttpContext.RequestAborted);

        if (account is null || !account.IsActive)
        {
            context.Fail(new RejectedSessionException(
                account is null ? AccountMissing : AccountSuspended));
            return;
        }

        foreach (var claim in identity.FindAll(ClaimTypes.Role).ToList())
            identity.RemoveClaim(claim);

        identity.AddClaim(new Claim(ClaimTypes.Role, account.Role));
    }

    /// <summary>401 yanıtı diğer hatalarla aynı biçimde döner.</summary>
    public override Task Challenge(JwtBearerChallengeContext context)
    {
        context.HandleResponse();
        context.Response.StatusCode = StatusCodes.Status401Unauthorized;
        context.Response.Headers.WWWAuthenticate =
            JwtBearerDefaults.AuthenticationScheme;

        var message = context.AuthenticateFailure is RejectedSessionException e
            ? e.Message
            : SessionExpired;

        return context.Response.WriteAsJsonAsync(new { message });
    }

    public override Task Forbidden(ForbiddenContext context) =>
        context.Response.WriteAsJsonAsync(new { message = AdminRequired });
}
