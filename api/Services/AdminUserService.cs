using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs;
using Takvim.Api.DTOs.Admin;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>
/// Yöneticinin kullanıcı işlemleri: listeleme, rol değiştirme,
/// hesabı askıya alma ve silme.
/// </summary>
public class AdminUserService
{
    /// <summary>Yönetici işlemlerini sıraya koyan veritabanı kilidi.</summary>
    private const long AdminLock = 4587_07;

    private readonly AppDbContext _db;
    private readonly ILogger<AdminUserService> _logger;

    public AdminUserService(
        AppDbContext db,
        ILogger<AdminUserService> logger)
    {
        _db = db;
        _logger = logger;
    }

    private static readonly Expression<Func<AppUser, AdminUserResponse>>
        ToResponse = x => new AdminUserResponse(
            x.Id,
            x.Name,
            x.Email,
            x.Role,
            x.IsActive,
            x.CreatedAtUtc,
            x.LastLoginAtUtc,
            x.Calendars.Count,
            x.Calendars.SelectMany(c => c.Events).Count());

    /// <summary>Kullanıcılar; en yeni kayıt önce.</summary>
    public async Task<PagedResponse<AdminUserResponse>> ListAsync(
        AdminUserQuery query)
    {
        var users = _db.Users.AsNoTracking();

        if (query.Role is { } role)
            users = users.Where(x => x.Role == role);

        if (query.IsActive is { } isActive)
            users = users.Where(x => x.IsActive == isActive);

        foreach (var term in TurkishText.Fold(query.Q ?? "").Split(
            (char[]?)null, StringSplitOptions.RemoveEmptyEntries))
        {
            users = users.Where(x =>
                AppDbContext.Translate(
                    x.Name,
                    TurkishText.FoldedLetters,
                    TurkishText.FoldedReplacements)
                    .ToLower().Contains(term) ||
                x.Email.Contains(term));
        }

        return new PagedResponse<AdminUserResponse>(
            await users
                .OrderByDescending(x => x.CreatedAtUtc)
                .ThenByDescending(x => x.Id)
                .Skip((query.Page - 1) * query.PageSize)
                .Take(query.PageSize)
                .Select(ToResponse)
                .ToListAsync(),
            query.Page,
            query.PageSize,
            await users.CountAsync());
    }

    public async Task<AdminUserResponse> GetAsync(int id) =>
        await _db.Users
            .AsNoTracking()
            .Where(x => x.Id == id)
            .Select(ToResponse)
            .FirstOrDefaultAsync()
        ?? throw UserNotFound();

    public async Task<AdminUserResponse> SetRoleAsync(
        int adminId,
        int userId,
        string role)
    {
        await ChangeAsync(adminId, userId, user => user.Role = role);

        _logger.LogInformation(
            "Yönetici {AdminId}, kullanıcı {UserId} rolünü {Role} yaptı.",
            adminId, userId, role);

        return await GetAsync(userId);
    }

    public async Task<AdminUserResponse> SetActiveAsync(
        int adminId,
        int userId,
        bool isActive)
    {
        await ChangeAsync(adminId, userId, user => user.IsActive = isActive);

        _logger.LogInformation(
            "Yönetici {AdminId}, kullanıcı {UserId} hesabını {Status}.",
            adminId, userId, isActive ? "yeniden açtı" : "askıya aldı");

        return await GetAsync(userId);
    }

    /// <summary>
    /// Hesabı takvimleri, etkinlikleri ve kategorileriyle birlikte siler.
    /// </summary>
    public async Task DeleteAsync(int adminId, int userId)
    {
        await ChangeAsync(adminId, userId, user => _db.Users.Remove(user));

        _logger.LogInformation(
            "Yönetici {AdminId}, kullanıcı {UserId} hesabını sildi.",
            adminId, userId);
    }

    /// <summary>
    /// Yönetici kendi hesabını değiştiremez ve işlemler sırayla yapılır:
    /// iki yönetici aynı anda birbirinin yetkisini alıp sistemi
    /// yöneticisiz bırakamaz.
    /// </summary>
    private async Task ChangeAsync(
        int adminId,
        int userId,
        Action<AppUser> change)
    {
        if (adminId == userId)
            throw AppException.Conflict(
                "Kendi hesabınız üzerinde bu işlemi yapamazsınız.");

        await using var transaction =
            await _db.Database.BeginTransactionAsync();

        await _db.Database.ExecuteSqlAsync(
            $"SELECT pg_advisory_xact_lock({AdminLock})");

        // Kilit beklenirken bu yöneticinin yetkisi alınmış olabilir.
        var isStillAdmin = await _db.Users.AnyAsync(x =>
            x.Id == adminId && x.IsActive && x.Role == UserRoles.Admin);

        if (!isStillAdmin)
            throw AppException.Forbidden("Yönetici yetkiniz kaldırılmış.");

        change(await _db.Users.FirstOrDefaultAsync(x => x.Id == userId)
            ?? throw UserNotFound());

        await _db.SaveChangesAsync();
        await transaction.CommitAsync();
    }

    private static AppException UserNotFound() =>
        AppException.NotFound("Kullanıcı bulunamadı.");
}
