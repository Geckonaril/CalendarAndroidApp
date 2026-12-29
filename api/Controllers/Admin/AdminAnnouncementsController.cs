using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Takvim.Api.DTOs.Announcements;
using Takvim.Api.Models;
using Takvim.Api.Services;

namespace Takvim.Api.Controllers.Admin;

/// <summary>Duyuru yönetimi. Yalnızca yöneticiler erişebilir.</summary>
[ApiController]
[Authorize(Roles = UserRoles.Admin)]
[Route("api/admin/announcements")]
[Produces("application/json")]
[ProducesResponseType(StatusCodes.Status401Unauthorized)]
[ProducesResponseType(StatusCodes.Status403Forbidden)]
public class AdminAnnouncementsController : ControllerBase
{
    private readonly AnnouncementService _announcements;

    public AdminAnnouncementsController(AnnouncementService announcements)
    {
        _announcements = announcements;
    }

    /// <summary>Süresi dolanlar dahil tüm duyuruları listeler.</summary>
    [HttpGet]
    [ProducesResponseType<List<AnnouncementResponse>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<AnnouncementResponse>>> GetAll()
    {
        return Ok(await _announcements.ListAsync(activeOnly: false));
    }

    /// <summary>Tek bir duyuruyu döner.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<AnnouncementResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AnnouncementResponse>> GetById(int id)
    {
        return Ok(await _announcements.GetAsync(id));
    }

    /// <summary>Tüm kullanıcılara yeni duyuru yayınlar.</summary>
    [HttpPost]
    [ProducesResponseType<AnnouncementResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<AnnouncementResponse>> Create(
        AnnouncementRequest request)
    {
        var created = await _announcements.CreateAsync(request);

        return CreatedAtAction(
            nameof(GetById),
            new { id = created.Id },
            created);
    }

    /// <summary>Duyuruyu düzenler.</summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<AnnouncementResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AnnouncementResponse>> Update(
        int id,
        AnnouncementRequest request)
    {
        return Ok(await _announcements.UpdateAsync(id, request));
    }

    /// <summary>Duyuruyu siler.</summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        await _announcements.DeleteAsync(id);
        return NoContent();
    }
}
