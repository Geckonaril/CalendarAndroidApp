using System.Security.Cryptography;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>
/// Kullanıcının kendi hesabıyla ilgili işlemler ve parola kuralları.
/// </summary>
public class AccountService
{
    /// <summary>Karıştırılması kolay harf ve rakamlar (0/O, 1/l) yoktur.</summary>
    private const string TemporaryPasswordLetters =
        "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789";

    private const int TemporaryPasswordLength = 12;

    private readonly AppDbContext _db;
    private readonly IPasswordHasher<AppUser> _hasher;

    public AccountService(
        AppDbContext db,
        IPasswordHasher<AppUser> hasher)
    {
        _db = db;
        _hasher = hasher;
    }

    public async Task<AppUser> FindAsync(int userId) =>
        await _db.Users.FirstOrDefaultAsync(x => x.Id == userId)
        ?? throw AppException.NotFound("Kullanıcı bulunamadı.");

    public async Task<AppUser> RenameAsync(int userId, string name)
    {
        var user = await FindAsync(userId);
        name = name.Trim();

        if (name.Length < 2)
            throw AppException.BadRequest("Ad en az 2 karakter olmalıdır.");

        user.Name = name;
        await _db.SaveChangesAsync();
        return user;
    }

    /// <summary>
    /// Parolayı değiştirir ve daha önce verilmiş tüm tokenları
    /// geçersiz kılar; diğer cihazlardaki oturumlar kapanır.
    /// </summary>
    public async Task<AppUser> ChangePasswordAsync(
        int userId,
        string currentPassword,
        string newPassword)
    {
        var user = await FindAsync(userId);
        EnsurePassword(user, currentPassword);

        if (currentPassword == newPassword)
            throw AppException.BadRequest(
                "Yeni parola mevcut paroladan farklı olmalıdır.");

        SetPassword(user, newPassword);
        await _db.SaveChangesAsync();
        return user;
    }

    /// <summary>
    /// Kullanıcıya rastgele bir geçici parola verir ve açık
    /// oturumlarını kapatır. Parola yalnızca bir kez döner.
    /// </summary>
    public async Task<string> ResetPasswordAsync(int userId)
    {
        var user = await FindAsync(userId);
        var password = RandomNumberGenerator.GetString(
            TemporaryPasswordLetters, TemporaryPasswordLength);

        SetPassword(user, password);
        await _db.SaveChangesAsync();
        return password;
    }

    /// <summary>
    /// Hesabı tüm verileriyle siler. Tek yönetici, yerine birini
    /// atamadan hesabını silemez.
    /// </summary>
    public async Task DeleteAsync(int userId, string password)
    {
        await using var transaction =
            await _db.Database.BeginTransactionAsync();

        await AdminLock.AcquireAsync(_db);

        var user = await FindAsync(userId);
        EnsurePassword(user, password);

        if (user.Role == UserRoles.Admin &&
            !await _db.Users.AnyAsync(x =>
                x.Id != userId && x.IsActive && x.Role == UserRoles.Admin))
        {
            throw AppException.Conflict(
                "Tek yönetici sizsiniz. Hesabınızı silmeden önce " +
                "başka bir kullanıcıyı yönetici yapın.");
        }

        _db.Users.Remove(user);
        await _db.SaveChangesAsync();
        await transaction.CommitAsync();
    }

    private void SetPassword(AppUser user, string password)
    {
        user.PasswordHash = _hasher.HashPassword(user, password);
        user.TokenVersion++;
    }

    /// <summary>
    /// 401 yerine 400 döner: oturum geçerlidir, yalnızca
    /// yazılan parola yanlıştır.
    /// </summary>
    private void EnsurePassword(AppUser user, string password)
    {
        var result = _hasher.VerifyHashedPassword(
            user, user.PasswordHash, password);

        if (result == PasswordVerificationResult.Failed)
            throw AppException.BadRequest("Parolanız hatalı.");
    }
}
