using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Takvim.Api.DTOs.Announcements;
using Takvim.Api.Services;

namespace Takvim.Api.Controllers;

/// <summary>Kullanıcılara gösterilen duyurular.</summary>
[ApiController]
[Authorize]
[Route("api/announcements")]
[Produces("application/json")]
public class AnnouncementsController : ControllerBase
{
    private readonly AnnouncementService _announcements;

    public AnnouncementsController(AnnouncementService announcements)
    {
        _announcements = announcements;
    }

    /// <summary>Süresi dolmamış duyuruları döner; en yeni önce.</summary>
    [HttpGet]
    [ProducesResponseType<List<AnnouncementResponse>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<AnnouncementResponse>>> GetActive()
    {
        return Ok(await _announcements.ListAsync(activeOnly: true));
    }
}
