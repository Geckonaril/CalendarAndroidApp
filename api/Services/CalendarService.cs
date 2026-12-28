using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>Varsayılan takvim kuralını tek yerde yönetir.</summary>
public class CalendarService
{
    private readonly AppDbContext _db;

    public CalendarService(AppDbContext db)
    {
        _db = db;
    }

    /// <summary>Yeni kullanıcılar için oluşturulan ilk takvim.</summary>
    public static Calendar CreateDefault() => new()
    {
        Name = "Kişisel",
        ColorHex = "#6655D9",
        IsDefault = true
    };

    /// <summary>
    /// Kullanıcının varsayılan takviminin kimliğini döndürür;
    /// hiç takvimi yoksa bir tane oluşturur.
    /// </summary>
    public async Task<int> GetDefaultIdAsync(int userId)
    {
        var existing = await FindDefaultIdAsync(userId);

        if (existing.HasValue)
            return existing.Value;

        var calendar = CreateDefault();
        calendar.UserId = userId;

        _db.Calendars.Add(calendar);

        try
        {
            await _db.SaveChangesAsync();
            return calendar.Id;
        }
        catch (DbUpdateException)
        {
            // Aynı anda gelen ikinci istek takvimi oluşturmuş olabilir;
            // tekil index ikinci varsayılan takvimi engeller.
            _db.Entry(calendar).State = EntityState.Detached;

            return await FindDefaultIdAsync(userId)
                ?? throw new InvalidOperationException(
                    "Varsayılan takvim oluşturulamadı.");
        }
    }

    /// <summary>Kullanıcının varsayılan takvimini değiştirir.</summary>
    public async Task SetDefaultAsync(int userId, int calendarId)
    {
        await using var transaction =
            await _db.Database.BeginTransactionAsync();

        // Önce eski varsayılan kaldırılır; aksi halde tekil index
        // iki varsayılan takvime izin vermez.
        await _db.Calendars
            .Where(x => x.UserId == userId
                && x.IsDefault
                && x.Id != calendarId)
            .ExecuteUpdateAsync(s =>
                s.SetProperty(x => x.IsDefault, false));

        await _db.Calendars
            .Where(x => x.UserId == userId && x.Id == calendarId)
            .ExecuteUpdateAsync(s =>
                s.SetProperty(x => x.IsDefault, true));

        await transaction.CommitAsync();
    }

    private Task<int?> FindDefaultIdAsync(int userId) =>
        _db.Calendars
            .Where(x => x.UserId == userId)
            .OrderByDescending(x => x.IsDefault)
            .ThenBy(x => x.Id)
            .Select(x => (int?)x.Id)
            .FirstOrDefaultAsync();
}
