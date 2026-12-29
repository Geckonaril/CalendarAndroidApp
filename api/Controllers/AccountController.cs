using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Takvim.Api.DTOs.Account;
using Takvim.Api.DTOs.Auth;
using Takvim.Api.Infrastructure;
using Takvim.Api.Services;

namespace Takvim.Api.Controllers;

/// <summary>Kullanıcının kendi hesabı: ad, parola ve silme.</summary>
[ApiController]
[Authorize]
[Route("api/account")]
[Produces("application/json")]
public class AccountController : ControllerBase
{
    private readonly AccountService _account;
    private readonly JwtTokenService _tokens;

    public AccountController(AccountService account, JwtTokenService tokens)
    {
        _account = account;
        _tokens = tokens;
    }

    /// <summary>Kullanıcının adını değiştirir.</summary>
    [HttpPut]
    [ProducesResponseType<UserResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<ActionResult<UserResponse>> Update(
        AccountRequest request)
    {
        var user = await _account.RenameAsync(
            User.GetUserId(), request.Name);

        return Ok(UserResponse.From(user));
    }

    /// <summary>
    /// Parolayı değiştirir. Diğer cihazlardaki oturumlar kapanır;
    /// bu cihazın kullanması için yeni JWT döner.
    /// </summary>
    [EnableRateLimiting(AuthRateLimit.Policy)]
    [HttpPut("password")]
    [ProducesResponseType<AuthResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
    public async Task<ActionResult<AuthResponse>> ChangePassword(
        PasswordChangeRequest request)
    {
        var user = await _account.ChangePasswordAsync(
            User.GetUserId(),
            request.CurrentPassword,
            request.NewPassword);

        return Ok(_tokens.CreateToken(user));
    }

    /// <summary>
    /// Hesabı tüm takvim, etkinlik ve kategorileriyle kalıcı olarak
    /// siler. Parola istekte gönderildiği için POST kullanılır.
    /// </summary>
    [EnableRateLimiting(AuthRateLimit.Policy)]
    [HttpPost("delete")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
    public async Task<IActionResult> Delete(AccountDeletionRequest request)
    {
        await _account.DeleteAsync(User.GetUserId(), request.Password);
        return NoContent();
    }
}
