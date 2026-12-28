using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Takvim.Api.DTOs.Reminders;
using Takvim.Api.Infrastructure;
using Takvim.Api.Services;

namespace Takvim.Api.Controllers;

/// <summary>
/// Etkinlik hatırlatıcılarını yönetir. Her kullanıcı yalnızca
/// kendi etkinliklerinin hatırlatıcılarına erişebilir.
/// </summary>
[ApiController]
[Authorize]
[Route("api")]
[Produces("application/json")]
public class RemindersController : ControllerBase
{
    private readonly ReminderService _reminders;

    public RemindersController(ReminderService reminders)
    {
        _reminders = reminders;
    }

    /// <summary>
    /// Aralıkta (en fazla 92 gün) gerçekleşecek hatırlatmaları zaman
    /// sırasıyla döner. Tekrarlayan etkinliklerde her tekrar ayrı
    /// kayıttır. Mobil uygulama bildirimleri bu listeyle kurar.
    /// </summary>
    [HttpGet("reminders")]
    [ProducesResponseType<List<ReminderOccurrenceResponse>>(
        StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<List<ReminderOccurrenceResponse>>>
        GetUpcoming([FromQuery] DateTime? from, [FromQuery] DateTime? to)
    {
        if (from is null || to is null)
            throw AppException.BadRequest(
                "from ve to parametreleri gönderilmelidir.");

        return Ok(await _reminders.ListUpcomingAsync(
            User.GetUserId(), from.Value, to.Value));
    }

    /// <summary>Tek bir hatırlatıcıyı döner.</summary>
    [HttpGet("reminders/{id:int}")]
    [ProducesResponseType<ReminderResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<ReminderResponse>> GetById(int id)
    {
        return Ok(await _reminders.GetAsync(User.GetUserId(), id));
    }

    /// <summary>
    /// Hatırlatıcının zamanını değiştirir, açar veya kapatır.
    /// </summary>
    [HttpPut("reminders/{id:int}")]
    [ProducesResponseType<ReminderResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<ReminderResponse>> Update(
        int id,
        ReminderRequest request)
    {
        return Ok(await _reminders.UpdateAsync(
            User.GetUserId(), id, request));
    }

    /// <summary>Hatırlatıcıyı siler.</summary>
    [HttpDelete("reminders/{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        await _reminders.DeleteAsync(User.GetUserId(), id);
        return NoContent();
    }

    /// <summary>Etkinliğin hatırlatıcılarını listeler.</summary>
    [HttpGet("events/{eventId:int}/reminders")]
    [ProducesResponseType<List<ReminderResponse>>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<List<ReminderResponse>>> GetForEvent(
        int eventId)
    {
        return Ok(await _reminders.ListForEventAsync(
            User.GetUserId(), eventId));
    }

    /// <summary>
    /// Etkinliğe hatırlatıcı ekler (etkinlik başına en fazla 5).
    /// Tekrarlayan etkinlikte serinin tamamı için geçerlidir.
    /// </summary>
    [HttpPost("events/{eventId:int}/reminders")]
    [ProducesResponseType<ReminderResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<ReminderResponse>> Create(
        int eventId,
        ReminderRequest request)
    {
        var created = await _reminders.CreateAsync(
            User.GetUserId(), eventId, request);

        return CreatedAtAction(
            nameof(GetById),
            new { id = created.Id },
            created);
    }
}
