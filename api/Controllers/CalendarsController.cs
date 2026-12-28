using System.Linq.Expressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Calendars;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;
using Takvim.Api.Services;

namespace Takvim.Api.Controllers;

/// <summary>
/// Kullanıcının takvimlerini yönetir: oluşturma, düzenleme, silme,
/// varsayılan takvimi seçme ve takvimleri gösterme/gizleme.
/// </summary>
[ApiController]
[Authorize]
[Route("api/calendars")]
[Produces("application/json")]
public class CalendarsController : ControllerBase
{
    private const string CalendarNotFound = "Takvim bulunamadı.";

    private readonly AppDbContext _db;
    private readonly CalendarService _calendars;

    public CalendarsController(AppDbContext db, CalendarService calendars)
    {
        _db = db;
        _calendars = calendars;
    }

    /// <summary>
    /// Takvimleri listeler; varsayılan takvim ilk sıradadır.
    /// Hiç takvimi olmayan kullanıcı için varsayılan takvim oluşturulur.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<List<CalendarResponse>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<CalendarResponse>>> GetAll()
    {
        var userId = User.GetUserId();

        await _calendars.GetDefaultIdAsync(userId);

        return Ok(await ListAsync(userId));
    }

    /// <summary>Tek bir takvimin bilgilerini döner.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<CalendarResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<CalendarResponse>> GetById(int id)
    {
        return Ok(await LoadAsync(User.GetUserId(), id));
    }

    /// <summary>Yeni takvim oluşturur.</summary>
    [HttpPost]
    [ProducesResponseType<CalendarResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<CalendarResponse>> Create(
        CalendarRequest request)
    {
        var userId = User.GetUserId();

        await EnsureNameIsFreeAsync(userId, request.Name);

        // İlk takvim her zaman varsayılan olmalıdır.
        await _calendars.GetDefaultIdAsync(userId);

        var calendar = new Calendar { UserId = userId };
        Apply(calendar, request);

        _db.Calendars.Add(calendar);
        await _db.SaveChangesAsync();

        if (request.IsDefault)
            await _calendars.SetDefaultAsync(userId, calendar.Id);

        return CreatedAtAction(
            nameof(GetById),
            new { id = calendar.Id },
            await LoadAsync(userId, calendar.Id));
    }

    /// <summary>Takvimin adını, açıklamasını ve rengini günceller.</summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<CalendarResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<CalendarResponse>> Update(
        int id,
        CalendarRequest request)
    {
        var userId = User.GetUserId();
        var calendar = await FindAsync(userId, id);

        await EnsureNameIsFreeAsync(userId, request.Name, id);

        Apply(calendar, request);
        await _db.SaveChangesAsync();

        if (request.IsDefault && !calendar.IsDefault)
            await _calendars.SetDefaultAsync(userId, id);

        return Ok(await LoadAsync(userId, id));
    }

    /// <summary>
    /// Gösterilecek takvimleri belirler: listedekiler gösterilir,
    /// diğerleri gizlenir. Güncel takvim listesini döner.
    /// </summary>
    [HttpPut("visibility")]
    [ProducesResponseType<List<CalendarResponse>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<CalendarResponse>>> SetVisibility(
        CalendarVisibilityRequest request)
    {
        var userId = User.GetUserId();
        var visibleIds = request.VisibleCalendarIds;

        await _db.Calendars
            .Where(x => x.UserId == userId)
            .ExecuteUpdateAsync(s => s.SetProperty(
                x => x.IsVisible,
                x => visibleIds.Contains(x.Id)));

        return Ok(await ListAsync(userId));
    }

    /// <summary>
    /// Takvimi içindeki etkinliklerle birlikte siler.
    /// Varsayılan takvim silinemez.
    /// </summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> Delete(int id)
    {
        var calendar = await FindAsync(User.GetUserId(), id);

        if (calendar.IsDefault)
            throw AppException.Conflict(
                "Varsayılan takvim silinemez. " +
                "Önce başka bir takvimi varsayılan yapın.");

        _db.Calendars.Remove(calendar);
        await _db.SaveChangesAsync();

        return NoContent();
    }

    // ---------------------------------------------------------------

    private static readonly Expression<Func<Calendar, CalendarResponse>>
        ToResponse = x => new CalendarResponse(
            x.Id,
            x.Name,
            x.Description,
            x.ColorHex,
            x.IsVisible,
            x.IsDefault,
            x.Events.Count);

    private Task<List<CalendarResponse>> ListAsync(int userId) =>
        _db.Calendars
            .AsNoTracking()
            .Where(x => x.UserId == userId)
            .OrderByDescending(x => x.IsDefault)
            .ThenBy(x => x.Id)
            .Select(ToResponse)
            .ToListAsync();

    private async Task<CalendarResponse> LoadAsync(int userId, int id) =>
        await _db.Calendars
            .AsNoTracking()
            .Where(x => x.Id == id && x.UserId == userId)
            .Select(ToResponse)
            .FirstOrDefaultAsync()
        ?? throw AppException.NotFound(CalendarNotFound);

    private async Task<Calendar> FindAsync(int userId, int id) =>
        await _db.Calendars.FirstOrDefaultAsync(x =>
            x.Id == id && x.UserId == userId)
        ?? throw AppException.NotFound(CalendarNotFound);

    private async Task EnsureNameIsFreeAsync(
        int userId,
        string name,
        int? exceptId = null)
    {
        var names = await _db.Calendars
            .Where(x => x.UserId == userId && x.Id != exceptId)
            .Select(x => x.Name)
            .ToListAsync();

        if (names.Any(x => TurkishText.EqualsIgnoreCase(x, name)))
            throw AppException.Conflict("Bu adda bir takviminiz zaten var.");
    }

    private static void Apply(Calendar calendar, CalendarRequest request)
    {
        calendar.Name = request.Name.Trim();
        calendar.ColorHex = request.ColorHex.ToUpperInvariant();
        calendar.Description = string.IsNullOrWhiteSpace(request.Description)
            ? null
            : request.Description.Trim();
    }
}
