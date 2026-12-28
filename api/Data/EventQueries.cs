using Microsoft.EntityFrameworkCore;
using Takvim.Api.Models;

namespace Takvim.Api.Data;

/// <summary>Etkinlikler için ortak sorgular.</summary>
public static class EventQueries
{
    /// <summary>
    /// Kullanıcının etkinlikleri; yanıta çevrilmeleri için gereken
    /// takvim, kategori ve hatırlatıcı bilgileriyle birlikte, salt okunur.
    /// </summary>
    public static IQueryable<CalendarEvent> OwnedBy(
        this DbSet<CalendarEvent> events,
        int userId) =>
        events
            .AsNoTracking()
            .Include(x => x.Calendar)
            .Include(x => x.Category)
            .Include(x => x.Reminders)
            .Where(x => x.Calendar.UserId == userId);
}
