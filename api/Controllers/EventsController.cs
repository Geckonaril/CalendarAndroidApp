using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Events;
using Takvim.Api.Models;

namespace Takvim.Api.Controllers;

/// <summary>
/// Etkinlik yönetimi için RESTful CRUD uç noktaları.
/// Her kullanıcı yalnızca kendi takvimlerindeki etkinliklere erişebilir.
/// </summary>
[ApiController]
[Authorize]
[Route("api/events")]
[Produces("application/json")]
public class EventsController : ControllerBase
{
    private const string DefaultCalendarName = "Kişisel";
    private static readonly TimeSpan MaxListRange = TimeSpan.FromDays(366);

    private readonly AppDbContext _db;

    public EventsController(AppDbContext db)
    {
        _db = db;
    }

    /// <summary>
    /// Kullanıcının etkinliklerini listeler.
    /// from/to verilirse bu aralıkla kesişen etkinlikler döner.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<List<EventResponse>>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<List<EventResponse>>> GetAll(
        [FromQuery] DateTime? from,
        [FromQuery] DateTime? to)
    {
        var userId = CurrentUserId();

        var query = _db.Events
            .AsNoTracking()
            .Where(x => x.Calendar.UserId == userId);

        if (from.HasValue && to.HasValue)
        {
            var fromUtc = ToUtc(from.Value);
            var toUtc = ToUtc(to.Value);

            if (toUtc <= fromUtc)
                return BadRequest(new
                {
                    message = "Bitiş tarihi başlangıç tarihinden sonra olmalıdır."
                });

            if (toUtc - fromUtc > MaxListRange)
                return BadRequest(new
                {
                    message = "Tek seferde en fazla 366 günlük aralık listelenebilir."
                });

            // Aralıkla kesişen etkinlikler (birden çok güne yayılanlar dahil).
            query = query.Where(x =>
                x.StartAtUtc < toUtc && x.EndAtUtc >= fromUtc);
        }
        else if (from.HasValue || to.HasValue)
        {
            return BadRequest(new
            {
                message = "from ve to parametreleri birlikte gönderilmelidir."
            });
        }

        var events = await query
            .OrderBy(x => x.StartAtUtc)
            .ThenBy(x => x.Id)
            .Select(ToResponse)
            .ToListAsync();

        return Ok(events);
    }

    /// <summary>Tek bir etkinliğin ayrıntılarını döner.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<EventResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<EventResponse>> GetById(int id)
    {
        var userId = CurrentUserId();

        var item = await _db.Events
            .AsNoTracking()
            .Where(x => x.Id == id && x.Calendar.UserId == userId)
            .Select(ToResponse)
            .FirstOrDefaultAsync();

        if (item is null)
            return NotFound(new { message = "Etkinlik bulunamadı." });

        return Ok(item);
    }

    /// <summary>Yeni etkinlik oluşturur.</summary>
    [HttpPost]
    [ProducesResponseType<EventResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<EventResponse>> Create(
        EventRequest request)
    {
        var userId = CurrentUserId();

        var validation = await ValidateAsync(request, userId);
        if (validation is not null) return validation;

        var calendarId = request.CalendarId
            ?? await GetOrCreateDefaultCalendarIdAsync(userId);

        var entity = new CalendarEvent { CalendarId = calendarId };
        Apply(entity, request);

        _db.Events.Add(entity);
        await _db.SaveChangesAsync();

        var created = await LoadResponseAsync(entity.Id);

        return CreatedAtAction(
            nameof(GetById),
            new { id = entity.Id },
            created);
    }

    /// <summary>Var olan etkinliği günceller.</summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<EventResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<EventResponse>> Update(
        int id,
        EventRequest request)
    {
        var userId = CurrentUserId();

        var entity = await _db.Events
            .FirstOrDefaultAsync(x =>
                x.Id == id && x.Calendar.UserId == userId);

        if (entity is null)
            return NotFound(new { message = "Etkinlik bulunamadı." });

        var validation = await ValidateAsync(request, userId);
        if (validation is not null) return validation;

        if (request.CalendarId.HasValue)
            entity.CalendarId = request.CalendarId.Value;

        Apply(entity, request);

        await _db.SaveChangesAsync();

        return Ok(await LoadResponseAsync(entity.Id));
    }

    /// <summary>Etkinliği ve bağlı hatırlatıcılarını siler.</summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        var userId = CurrentUserId();

        var deleted = await _db.Events
            .Where(x => x.Id == id && x.Calendar.UserId == userId)
            .ExecuteDeleteAsync();

        if (deleted == 0)
            return NotFound(new { message = "Etkinlik bulunamadı." });

        return NoContent();
    }

    // ---------------------------------------------------------------

    private static readonly System.Linq.Expressions.Expression<
        Func<CalendarEvent, EventResponse>> ToResponse =
        x => new EventResponse(
            x.Id,
            x.Title,
            x.Description,
            x.Location,
            x.StartAtUtc,
            x.EndAtUtc,
            x.IsAllDay,
            x.CalendarId,
            x.Calendar.Name,
            x.Calendar.ColorHex,
            x.CategoryId,
            x.Category != null ? x.Category.Name : null,
            x.Category != null ? x.Category.ColorHex : null);

    private Task<EventResponse> LoadResponseAsync(int id) =>
        _db.Events
            .AsNoTracking()
            .Where(x => x.Id == id)
            .Select(ToResponse)
            .FirstAsync();

    private int CurrentUserId()
    {
        var value = User.FindFirstValue(ClaimTypes.NameIdentifier);

        return int.TryParse(value, out var id)
            ? id
            : throw new UnauthorizedAccessException(
                "Kullanıcı kimliği token içinde bulunamadı.");
    }

    private async Task<ActionResult?> ValidateAsync(
        EventRequest request,
        int userId)
    {
        if (string.IsNullOrWhiteSpace(request.Title))
            return BadRequest(new { message = "Başlık boş olamaz." });

        var start = ToUtc(request.StartAtUtc);
        var end = ToUtc(request.EndAtUtc);

        if (end < start)
            return BadRequest(new
            {
                message = "Bitiş zamanı başlangıç zamanından önce olamaz."
            });

        if (request.CalendarId.HasValue)
        {
            var ownsCalendar = await _db.Calendars.AnyAsync(x =>
                x.Id == request.CalendarId.Value && x.UserId == userId);

            if (!ownsCalendar)
                return BadRequest(new { message = "Takvim bulunamadı." });
        }

        if (request.CategoryId.HasValue)
        {
            var categoryExists = await _db.Categories
                .AnyAsync(x => x.Id == request.CategoryId.Value);

            if (!categoryExists)
                return BadRequest(new { message = "Kategori bulunamadı." });
        }

        return null;
    }

    private static void Apply(CalendarEvent entity, EventRequest request)
    {
        entity.Title = request.Title.Trim();
        entity.Description = NullIfEmpty(request.Description);
        entity.Location = NullIfEmpty(request.Location);
        entity.StartAtUtc = ToUtc(request.StartAtUtc);
        entity.EndAtUtc = ToUtc(request.EndAtUtc);
        entity.IsAllDay = request.IsAllDay;
        entity.CategoryId = request.CategoryId;
    }

    private async Task<int> GetOrCreateDefaultCalendarIdAsync(int userId)
    {
        var existing = await _db.Calendars
            .Where(x => x.UserId == userId)
            .OrderBy(x => x.Id)
            .Select(x => (int?)x.Id)
            .FirstOrDefaultAsync();

        if (existing.HasValue) return existing.Value;

        var calendar = new Calendar
        {
            Name = DefaultCalendarName,
            Description = "Varsayılan takvim",
            ColorHex = "#6655D9",
            UserId = userId
        };

        _db.Calendars.Add(calendar);
        await _db.SaveChangesAsync();

        return calendar.Id;
    }

    /// <summary>
    /// PostgreSQL "timestamp with time zone" sütunu yalnızca UTC kabul eder.
    /// Saat dilimi belirtilmemiş tarihler UTC kabul edilir.
    /// </summary>
    private static DateTime ToUtc(DateTime value) => value.Kind switch
    {
        DateTimeKind.Utc => value,
        DateTimeKind.Local => value.ToUniversalTime(),
        _ => DateTime.SpecifyKind(value, DateTimeKind.Utc)
    };

    private static string? NullIfEmpty(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}
