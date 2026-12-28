using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Admin;
using Takvim.Api.Models;

namespace Takvim.Api.Controllers.Admin;

/// <summary>Yönetim ekranının özet sayıları.</summary>
[ApiController]
[Authorize(Roles = UserRoles.Admin)]
[Route("api/admin/stats")]
[Produces("application/json")]
[ProducesResponseType(StatusCodes.Status401Unauthorized)]
[ProducesResponseType(StatusCodes.Status403Forbidden)]
public class AdminStatsController : ControllerBase
{
    /// <summary>"Yeni" sayılan kayıtların süresi.</summary>
    private static readonly TimeSpan NewUserPeriod = TimeSpan.FromDays(7);

    private readonly AppDbContext _db;
    private readonly TimeProvider _clock;

    public AdminStatsController(AppDbContext db, TimeProvider clock)
    {
        _db = db;
        _clock = clock;
    }

    /// <summary>
    /// Kullanıcı ve içerik sayılarını döner. Yeni kullanıcılar son
    /// yedi günde kaydolanlardır.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<AdminStatsResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<AdminStatsResponse>> Get()
    {
        var now = _clock.GetUtcNow().UtcDateTime;
        var newSince = now - NewUserPeriod;

        return Ok(new AdminStatsResponse(
            await _db.Users.CountAsync(),
            await _db.Users.CountAsync(x => x.Role == UserRoles.Admin),
            await _db.Users.CountAsync(x => !x.IsActive),
            await _db.Users.CountAsync(x => x.CreatedAtUtc >= newSince),
            await _db.Calendars.CountAsync(),
            await _db.Events.CountAsync(),
            await _db.Categories.CountAsync(x => x.UserId == null),
            await _db.Announcements.CountAsync(x =>
                x.ExpiresAtUtc == null || x.ExpiresAtUtc > now)));
    }
}
