using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Takvim.Api.DTOs;
using Takvim.Api.DTOs.Admin;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;
using Takvim.Api.Services;

namespace Takvim.Api.Controllers.Admin;

/// <summary>Kullanıcı yönetimi. Yalnızca yöneticiler erişebilir.</summary>
[ApiController]
[Authorize(Roles = UserRoles.Admin)]
[Route("api/admin/users")]
[Produces("application/json")]
[ProducesResponseType(StatusCodes.Status401Unauthorized)]
[ProducesResponseType(StatusCodes.Status403Forbidden)]
public class AdminUsersController : ControllerBase
{
    private readonly AdminUserService _users;

    public AdminUsersController(AdminUserService users)
    {
        _users = users;
    }

    /// <summary>
    /// Kullanıcıları listeler; ad veya e-postada arar, role ve
    /// hesap durumuna göre filtreler.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<PagedResponse<AdminUserResponse>>(
        StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<PagedResponse<AdminUserResponse>>> GetAll(
        [FromQuery] AdminUserQuery query)
    {
        return Ok(await _users.ListAsync(query));
    }

    /// <summary>Tek bir kullanıcının bilgilerini döner.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<AdminUserResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AdminUserResponse>> GetById(int id)
    {
        return Ok(await _users.GetAsync(id));
    }

    /// <summary>
    /// Kullanıcıyı yönetici yapar veya yetkisini alır.
    /// Değişiklik kullanıcının açık oturumlarında hemen geçerlidir.
    /// </summary>
    [HttpPut("{id:int}/role")]
    [ProducesResponseType<AdminUserResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<AdminUserResponse>> SetRole(
        int id,
        UserRoleRequest request)
    {
        return Ok(await _users.SetRoleAsync(
            User.GetUserId(), id, request.Role!));
    }

    /// <summary>
    /// Hesabı askıya alır veya yeniden açar. Askıdaki kullanıcı giriş
    /// yapamaz ve açık oturumu hemen sonlanır; verileri silinmez.
    /// </summary>
    [HttpPut("{id:int}/status")]
    [ProducesResponseType<AdminUserResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<AdminUserResponse>> SetStatus(
        int id,
        UserStatusRequest request)
    {
        return Ok(await _users.SetActiveAsync(
            User.GetUserId(), id, request.IsActive!.Value));
    }

    /// <summary>
    /// Kullanıcının parolasını rastgele bir geçici parolayla değiştirir
    /// ve açık oturumlarını kapatır. Parola yalnızca bu yanıtta görünür.
    /// </summary>
    [HttpPost("{id:int}/password-reset")]
    [ProducesResponseType<TemporaryPasswordResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<TemporaryPasswordResponse>> ResetPassword(
        int id)
    {
        return Ok(new TemporaryPasswordResponse(
            await _users.ResetPasswordAsync(User.GetUserId(), id)));
    }

    /// <summary>
    /// Hesabı tüm takvim, etkinlik ve kategorileriyle kalıcı olarak siler.
    /// </summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> Delete(int id)
    {
        await _users.DeleteAsync(User.GetUserId(), id);
        return NoContent();
    }
}
