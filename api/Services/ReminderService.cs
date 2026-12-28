using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Reminders;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>
/// Hatırlatıcı kayıtlarını yönetir ve hangi anlarda bildirim
/// gösterileceğini hesaplar. Bildirimi telefon gösterir; bu servis
/// tekrarları açarak kesin zamanları verir.
/// </summary>
public class ReminderService
{
    public const int MaxPerEvent = 5;

    /// <summary>En erken: 4 hafta önce.</summary>
    public const int MaxMinutesBefore = 28 * 24 * 60;

    /// <summary>Tüm gün etkinliğinde en geç: aynı gün 23.59.</summary>
    public const int MinAllDayMinutes = -(24 * 60 - 1);

    private static readonly TimeSpan MaxListRange = TimeSpan.FromDays(92);

    private const string ReminderNotFound = "Hatırlatıcı bulunamadı.";

    private readonly AppDbContext _db;
    private readonly RecurrenceService _recurrence;
    private readonly EventMapper _mapper;

    public ReminderService(
        AppDbContext db,
        RecurrenceService recurrence,
        EventMapper mapper)
    {
        _db = db;
        _recurrence = recurrence;
        _mapper = mapper;
    }

    // ---------------------------------------------------------------
    // Kurallar (etkinlik kaydedilirken de kullanılır)

    public static void Validate(int minutesBefore, bool isAllDay)
    {
        if (minutesBefore > MaxMinutesBefore)
            throw AppException.BadRequest(
                "Hatırlatma en fazla 4 hafta önce olabilir.");

        if (!isAllDay && minutesBefore < 0)
            throw AppException.BadRequest(
                "Hatırlatma zamanı etkinliğin başlangıcından sonra olamaz.");

        if (minutesBefore < MinAllDayMinutes)
            throw AppException.BadRequest(
                "Hatırlatma zamanı etkinlik gününden sonra olamaz.");
    }

    /// <summary>Listeyi doğrular, yinelenenleri çıkarır ve sıralar.</summary>
    public static List<int> Normalize(IEnumerable<int> minutes, bool isAllDay)
    {
        var values = minutes.Distinct().Order().ToList();

        if (values.Count > MaxPerEvent)
            throw AppException.BadRequest(
                $"Bir etkinliğe en fazla {MaxPerEvent} hatırlatıcı eklenebilir.");

        values.ForEach(x => Validate(x, isAllDay));
        return values;
    }

    // ---------------------------------------------------------------
    // Yaklaşan hatırlatmalar

    /// <summary>
    /// [from, to) aralığında gerçekleşecek hatırlatmalar, zaman sırasıyla.
    /// Kapalı olanlar da işaretiyle döner. Takvimin gizli olması yalnızca
    /// görünümü etkiler; hatırlatmaları durdurmaz.
    /// </summary>
    public async Task<List<ReminderOccurrenceResponse>> ListUpcomingAsync(
        int userId,
        DateTime from,
        DateTime to)
    {
        var (fromUtc, toUtc) = RequestDates.Range(from, to, MaxListRange);

        var latestStart = toUtc.AddMinutes(MaxMinutesBefore);

        var items = await _db.Events
            .OwnedBy(userId)
            .Where(x => x.Reminders.Count > 0 && x.StartAtUtc < latestStart)
            .Where(x =>
                x.Recurrence != null ||
                x.StartAtUtc >= fromUtc.AddMinutes(MinAllDayMinutes))
            .ToListAsync();

        return items
            .SelectMany(item => Occurrences(item, fromUtc, toUtc))
            .OrderBy(x => x.RemindAtUtc)
            .ThenBy(x => x.ReminderId)
            .ToList();
    }

    private IEnumerable<ReminderOccurrenceResponse> Occurrences(
        CalendarEvent item,
        DateTime fromUtc,
        DateTime toUtc)
    {
        // Hatırlatması aralığa düşebilecek tekrarların başlangıç aralığı.
        var firstStart = fromUtc.AddMinutes(
            item.Reminders.Min(x => x.MinutesBefore));
        var lastStart = toUtc.AddMinutes(
            item.Reminders.Max(x => x.MinutesBefore));

        foreach (var occurrence in
            _recurrence.Expand(item, firstStart, lastStart))
        {
            var response = _mapper.ToResponse(item, occurrence);

            foreach (var reminder in item.Reminders)
            {
                var remindAt =
                    occurrence.StartAtUtc.AddMinutes(-reminder.MinutesBefore);

                if (remindAt >= fromUtc && remindAt < toUtc)
                {
                    yield return new ReminderOccurrenceResponse(
                        reminder.Id,
                        reminder.MinutesBefore,
                        reminder.IsEnabled,
                        remindAt,
                        response);
                }
            }
        }
    }

    // ---------------------------------------------------------------
    // Kayıtlar

    public async Task<List<ReminderResponse>> ListForEventAsync(
        int userId,
        int eventId)
    {
        var item = await FindEventAsync(userId, eventId);

        return item.Reminders
            .OrderBy(x => x.MinutesBefore)
            .Select(EventMapper.ToResponse)
            .ToList();
    }

    public async Task<ReminderResponse> GetAsync(int userId, int id) =>
        EventMapper.ToResponse(await FindAsync(userId, id));

    public async Task<ReminderResponse> CreateAsync(
        int userId,
        int eventId,
        ReminderRequest request)
    {
        var item = await FindEventAsync(userId, eventId);
        var minutes = request.MinutesBefore!.Value;

        Validate(minutes, item.IsAllDay);

        if (item.Reminders.Count >= MaxPerEvent)
            throw AppException.BadRequest(
                $"Bir etkinliğe en fazla {MaxPerEvent} hatırlatıcı eklenebilir.");

        EnsureIsFree(item, minutes);

        var reminder = new Reminder
        {
            MinutesBefore = minutes,
            IsEnabled = request.IsEnabled
        };

        item.Reminders.Add(reminder);
        await _db.SaveChangesAsync();

        return EventMapper.ToResponse(reminder);
    }

    public async Task<ReminderResponse> UpdateAsync(
        int userId,
        int id,
        ReminderRequest request)
    {
        var reminder = await FindAsync(userId, id);
        var minutes = request.MinutesBefore!.Value;

        Validate(minutes, reminder.Event.IsAllDay);
        EnsureIsFree(reminder.Event, minutes, id);

        reminder.MinutesBefore = minutes;
        reminder.IsEnabled = request.IsEnabled;
        await _db.SaveChangesAsync();

        return EventMapper.ToResponse(reminder);
    }

    public async Task DeleteAsync(int userId, int id)
    {
        _db.Reminders.Remove(await FindAsync(userId, id));
        await _db.SaveChangesAsync();
    }

    // ---------------------------------------------------------------

    private async Task<CalendarEvent> FindEventAsync(int userId, int id) =>
        await _db.Events
            .Include(x => x.Reminders)
            .FirstOrDefaultAsync(x =>
                x.Id == id && x.Calendar.UserId == userId)
        ?? throw AppException.NotFound("Etkinlik bulunamadı.");

    private async Task<Reminder> FindAsync(int userId, int id) =>
        await _db.Reminders
            .Include(x => x.Event.Reminders)
            .FirstOrDefaultAsync(x =>
                x.Id == id && x.Event.Calendar.UserId == userId)
        ?? throw AppException.NotFound(ReminderNotFound);

    private static void EnsureIsFree(
        CalendarEvent item,
        int minutes,
        int? exceptId = null)
    {
        if (item.Reminders.Any(x =>
            x.MinutesBefore == minutes && x.Id != exceptId))
        {
            throw AppException.Conflict(
                "Bu etkinlikte aynı zamanda bir hatırlatıcı zaten var.");
        }
    }
}
