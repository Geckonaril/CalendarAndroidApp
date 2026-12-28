using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Takvim.Api.DTOs.Events;
using Takvim.Api.Infrastructure;
using Takvim.Api.Services;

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
    private readonly EventService _events;
    private readonly EventSearchService _search;

    public EventsController(EventService events, EventSearchService search)
    {
        _events = events;
        _search = search;
    }

    /// <summary>
    /// Etkinlikleri listeler. from ve to verilirse aralıkla kesişen
    /// etkinlikler, tekrarlayan seriler tekrarlarına ayrılarak döner.
    /// Verilmezse kayıtlı tüm etkinlikler (seriler tek kayıt olarak) döner.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<List<EventResponse>>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<List<EventResponse>>> GetAll(
        [FromQuery] DateTime? from,
        [FromQuery] DateTime? to)
    {
        var userId = User.GetUserId();

        if (from is null && to is null)
            return Ok(await _events.ListAllAsync(userId));

        if (from is null || to is null)
            throw AppException.BadRequest(
                "from ve to parametreleri birlikte gönderilmelidir.");

        return Ok(await _events.ListAsync(userId, from.Value, to.Value));
    }

    /// <summary>
    /// Etkinliklerde arar ve filtreler; sonuçlar sayfalanır. Metin, takvim,
    /// kategori, tarih aralığı, hatırlatıcı ve tekrar ölçütleri birlikte
    /// kullanılabilir. Tekrarlayan seriler tek kayıt olarak, dönemdeki en
    /// yakın tekrarıyla döner. Ölçüt verilmezse kullanıcının tüm
    /// etkinlikleri listelenir.
    /// </summary>
    [HttpGet("search")]
    [ProducesResponseType<EventSearchResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<EventSearchResponse>> Search(
        [FromQuery] EventSearchRequest request)
    {
        return Ok(await _search.SearchAsync(User.GetUserId(), request));
    }

    /// <summary>
    /// Tek bir etkinliğin ayrıntılarını döner. Tekrarlayan etkinliklerde
    /// occurrenceDate ile belirli bir tekrar istenebilir.
    /// </summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<EventResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<EventResponse>> GetById(
        int id,
        [FromQuery] DateOnly? occurrenceDate)
    {
        return Ok(await _events.GetAsync(
            User.GetUserId(), id, occurrenceDate));
    }

    /// <summary>Yeni etkinlik oluşturur.</summary>
    [HttpPost]
    [ProducesResponseType<EventResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<EventResponse>> Create(
        EventRequest request)
    {
        var created = await _events.CreateAsync(User.GetUserId(), request);

        return CreatedAtAction(
            nameof(GetById),
            new { id = created.Id },
            created);
    }

    /// <summary>
    /// Var olan etkinliği günceller. Tekrarlayan etkinliklerde kapsam
    /// (scope: This, Following, All) ve işlem yapılan tekrarın tarihi
    /// (occurrenceDate) belirtilir; istekteki saatler o tekrara aittir.
    /// </summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<EventResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<EventResponse>> Update(
        int id,
        EventRequest request,
        [FromQuery] EventScope scope = EventScope.All,
        [FromQuery] DateOnly? occurrenceDate = null)
    {
        return Ok(await _events.UpdateAsync(
            User.GetUserId(), id, request, scope, occurrenceDate));
    }

    /// <summary>
    /// Etkinliği siler. Tekrarlayan etkinliklerde kapsam
    /// (scope: This, Following, All) belirtilebilir.
    /// </summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(
        int id,
        [FromQuery] EventScope scope = EventScope.All,
        [FromQuery] DateOnly? occurrenceDate = null)
    {
        await _events.DeleteAsync(
            User.GetUserId(), id, scope, occurrenceDate);

        return NoContent();
    }
}
