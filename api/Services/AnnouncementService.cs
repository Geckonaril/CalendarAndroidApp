using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Announcements;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>Duyuruların yayınlanması ve listelenmesi.</summary>
public class AnnouncementService
{
    private readonly AppDbContext _db;
    private readonly TimeProvider _clock;

    public AnnouncementService(AppDbContext db, TimeProvider clock)
    {
        _db = db;
        _clock = clock;
    }

    private DateTime Now => _clock.GetUtcNow().UtcDateTime;

    private static Expression<Func<Announcement, AnnouncementResponse>>
        ToResponse(DateTime now) =>
        x => new AnnouncementResponse(
            x.Id,
            x.Title,
            x.Message,
            x.CreatedAtUtc,
            x.ExpiresAtUtc,
            x.ExpiresAtUtc == null || x.ExpiresAtUtc > now);

    /// <summary>En yeni önce; kullanıcılara yalnızca süresi dolmayanlar.</summary>
    public async Task<List<AnnouncementResponse>> ListAsync(bool activeOnly)
    {
        var now = Now;

        return await _db.Announcements
            .Where(x => !activeOnly ||
                x.ExpiresAtUtc == null || x.ExpiresAtUtc > now)
            .OrderByDescending(x => x.CreatedAtUtc)
            .ThenByDescending(x => x.Id)
            .Select(ToResponse(now))
            .ToListAsync();
    }

    public async Task<AnnouncementResponse> GetAsync(int id) =>
        await _db.Announcements
            .Where(x => x.Id == id)
            .Select(ToResponse(Now))
            .FirstOrDefaultAsync()
        ?? throw NotFound();

    public async Task<AnnouncementResponse> CreateAsync(
        AnnouncementRequest request)
    {
        var item = new Announcement { CreatedAtUtc = Now };
        Apply(item, request);

        _db.Announcements.Add(item);
        await _db.SaveChangesAsync();

        return await GetAsync(item.Id);
    }

    public async Task<AnnouncementResponse> UpdateAsync(
        int id,
        AnnouncementRequest request)
    {
        Apply(await FindAsync(id), request);
        await _db.SaveChangesAsync();

        return await GetAsync(id);
    }

    public async Task DeleteAsync(int id)
    {
        _db.Announcements.Remove(await FindAsync(id));
        await _db.SaveChangesAsync();
    }

    private void Apply(Announcement item, AnnouncementRequest request)
    {
        DateTime? expiresAt = request.ExpiresAtUtc is { } value
            ? RequestDates.ToUtc(value)
            : null;

        // Süresi dolmuş bir duyurunun metni tarihine dokunmadan düzeltilebilir.
        if (expiresAt <= Now && expiresAt != item.ExpiresAtUtc)
            throw AppException.BadRequest(
                "Duyurunun bitiş zamanı geçmişte olamaz.");

        item.Title = request.Title.Trim();
        item.Message = request.Message.Trim();
        item.ExpiresAtUtc = expiresAt;
    }

    private async Task<Announcement> FindAsync(int id) =>
        await _db.Announcements.FindAsync(id) ?? throw NotFound();

    private static AppException NotFound() =>
        AppException.NotFound("Duyuru bulunamadı.");
}
