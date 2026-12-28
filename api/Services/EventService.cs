using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Events;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>
/// Etkinlik işlemleri. Tekrarlayan serilerde değişikliğin
/// tek tekrara, sonrakilere veya tüm seriye uygulanmasını yönetir.
/// </summary>
public class EventService
{
    public static readonly TimeSpan MaxListRange = TimeSpan.FromDays(366);

    private const int MinYear = 1900;
    private const int MaxYear = 2200;

    private const string EventNotFound = "Etkinlik bulunamadı.";

    private readonly AppDbContext _db;
    private readonly CalendarService _calendars;
    private readonly RecurrenceService _recurrence;

    public EventService(
        AppDbContext db,
        CalendarService calendars,
        RecurrenceService recurrence)
    {
        _db = db;
        _calendars = calendars;
        _recurrence = recurrence;
    }

    // ---------------------------------------------------------------
    // Listeleme

    /// <summary>
    /// Aralıkla kesişen etkinlikleri döndürür;
    /// seriler tekrarlarına ayrılır.
    /// </summary>
    public async Task<List<EventResponse>> ListAsync(
        int userId,
        DateTime from,
        DateTime to)
    {
        var fromUtc = ToUtc(from);
        var toUtc = ToUtc(to);

        if (toUtc <= fromUtc)
            throw AppException.BadRequest(
                "Bitiş tarihi başlangıç tarihinden sonra olmalıdır.");

        if (toUtc - fromUtc > MaxListRange)
            throw AppException.BadRequest(
                "Tek seferde en fazla 366 günlük aralık listelenebilir.");

        EnsureSupportedYear(fromUtc);
        EnsureSupportedYear(toUtc);

        // Aralıktan önce bitmiş serileri elemek için kaba bir sınır;
        // kesin hesap RecurrenceService içinde yapılır.
        var seriesLimit = DateOnly.FromDateTime(fromUtc)
            .AddDays(-(int)MaxListRange.TotalDays);

        var items = await UserEvents(userId)
            .Where(x => x.StartAtUtc < toUtc)
            .Where(x =>
                (x.Recurrence == null &&
                    (x.EndAtUtc > fromUtc || x.StartAtUtc >= fromUtc)) ||
                (x.Recurrence != null &&
                    (x.Recurrence.Until == null ||
                     x.Recurrence.Until >= seriesLimit)))
            .ToListAsync();

        return items
            .SelectMany(item => _recurrence
                .Expand(item, fromUtc, toUtc)
                .Select(occurrence => ToResponse(item, occurrence)))
            .OrderBy(x => x.StartAtUtc)
            .ThenBy(x => x.Id)
            .ToList();
    }

    /// <summary>
    /// Kayıtlı tüm etkinlikleri döndürür;
    /// seriler ilk tekrarlarıyla tek kayıt olarak yer alır.
    /// </summary>
    public async Task<List<EventResponse>> ListAllAsync(int userId)
    {
        var items = await UserEvents(userId)
            .OrderBy(x => x.StartAtUtc)
            .ThenBy(x => x.Id)
            .ToListAsync();

        return items.Select(item => ToResponse(item)).ToList();
    }

    public async Task<EventResponse> GetAsync(
        int userId,
        int id,
        DateOnly? occurrenceDate)
    {
        var item = await UserEvents(userId)
            .FirstOrDefaultAsync(x => x.Id == id)
            ?? throw AppException.NotFound(EventNotFound);

        return occurrenceDate is { } date
            ? ToResponse(item, FindOccurrence(item, date))
            : ToResponse(item);
    }

    // ---------------------------------------------------------------
    // Oluşturma

    public async Task<EventResponse> CreateAsync(
        int userId,
        EventRequest request)
    {
        var values = await ValidateAsync(userId, request);

        var item = new CalendarEvent
        {
            CalendarId = values.CalendarId
                ?? await _calendars.GetDefaultIdAsync(userId)
        };

        Apply(item, values);

        _db.Events.Add(item);
        await _db.SaveChangesAsync();

        return await GetAsync(userId, item.Id, null);
    }

    // ---------------------------------------------------------------
    // Güncelleme

    public async Task<EventResponse> UpdateAsync(
        int userId,
        int id,
        EventRequest request,
        EventScope scope,
        DateOnly? occurrenceDate)
    {
        var item = await FindTrackedAsync(userId, id);
        var values = await ValidateAsync(userId, request);

        if (item.Recurrence is null)
        {
            Apply(item, values);
            await _db.SaveChangesAsync();

            return await GetAsync(userId, item.Id, null);
        }

        var occurrence = ResolveOccurrence(item, scope, occurrenceDate);

        // Bir serinin ilk tekrarı ve sonrası, serinin tamamıdır.
        if (scope == EventScope.Following &&
            occurrence.Date == _recurrence.LocalDate(item.StartAtUtc))
        {
            scope = EventScope.All;
        }

        return scope switch
        {
            EventScope.This =>
                await DetachOccurrenceAsync(userId, item, occurrence, values),

            EventScope.Following =>
                await SplitSeriesAsync(userId, item, occurrence, values),

            _ => await UpdateSeriesAsync(userId, item, occurrence, values)
        };
    }

    /// <summary>
    /// "Yalnızca bu etkinlik": tekrar seriden çıkarılır ve
    /// yeni değerleriyle bağımsız bir etkinlik olarak kaydedilir.
    /// </summary>
    private async Task<EventResponse> DetachOccurrenceAsync(
        int userId,
        CalendarEvent series,
        Occurrence occurrence,
        EventValues values)
    {
        series.ExcludedDates = [.. series.ExcludedDates, occurrence.Date];

        var single = new CalendarEvent
        {
            CalendarId = series.CalendarId,
            ParentEventId = series.Id
        };

        Apply(single, values with { Recurrence = null });

        _db.Events.Add(single);
        await _db.SaveChangesAsync();

        return await GetAsync(userId, single.Id, null);
    }

    /// <summary>
    /// "Bu ve sonraki etkinlikler": seri bir önceki günde bitirilir,
    /// seçilen tekrardan itibaren yeni bir seri başlar.
    /// </summary>
    private async Task<EventResponse> SplitSeriesAsync(
        int userId,
        CalendarEvent series,
        Occurrence occurrence,
        EventValues values)
    {
        await using var transaction =
            await _db.Database.BeginTransactionAsync();

        var next = new CalendarEvent { CalendarId = series.CalendarId };
        Apply(next, values);

        if (values.Recurrence is { } rule)
        {
            next.ExcludedDates = RecurrenceService.ShiftExcludedDates(
                series.ExcludedDates.Where(x => x > occurrence.Date),
                occurrence.Date,
                DayDelta(occurrence, values),
                rule.Frequency);
        }

        EndSeriesBefore(series, occurrence.Date);

        _db.Events.Add(next);
        await _db.SaveChangesAsync();

        // Bölünme gününden sonra ayrılmış tekil etkinlikler
        // artık yeni serinin parçasıdır.
        if (next.Recurrence is not null)
        {
            await DetachedAfter(series.Id, occurrence)
                .ExecuteUpdateAsync(s =>
                    s.SetProperty(x => x.ParentEventId, next.Id));
        }

        await RemoveSeriesIfEmptyAsync(series);
        await transaction.CommitAsync();

        return await GetAsync(userId, next.Id, null);
    }

    /// <summary>
    /// "Tüm etkinlikler": seçilen tekrarda yapılan gün ve saat
    /// kaydırması serinin tamamına uygulanır.
    /// </summary>
    private async Task<EventResponse> UpdateSeriesAsync(
        int userId,
        CalendarEvent series,
        Occurrence occurrence,
        EventValues values)
    {
        if (values.Recurrence is not { } rule)
        {
            // Tekrar kaldırıldı: seri, düzenlenen etkinliğe dönüşür.
            Apply(series, values);
            series.ExcludedDates = [];

            await _db.SaveChangesAsync();
            return await GetAsync(userId, series.Id, null);
        }

        var dayDelta = DayDelta(occurrence, values);

        var firstDate = RecurrenceService.ShiftSeriesStart(
            _recurrence.LocalDate(series.StartAtUtc), dayDelta, rule);

        var timeOfDay = TimeOnly.FromDateTime(
            _recurrence.ToLocal(values.StartAtUtc));

        var start = _recurrence.ToUtc(firstDate.ToDateTime(timeOfDay));

        var excluded = RecurrenceService.ShiftExcludedDates(
            series.ExcludedDates, occurrence.Date, dayDelta, rule.Frequency);

        Apply(series, values with
        {
            StartAtUtc = start,
            EndAtUtc = start + (values.EndAtUtc - values.StartAtUtc)
        });

        series.ExcludedDates = excluded;

        await _db.SaveChangesAsync();

        return await GetAsync(userId, series.Id, null);
    }

    // ---------------------------------------------------------------
    // Silme

    public async Task DeleteAsync(
        int userId,
        int id,
        EventScope scope,
        DateOnly? occurrenceDate)
    {
        var item = await FindTrackedAsync(userId, id);

        if (item.Recurrence is null || scope == EventScope.All)
        {
            // Bağlı hatırlatıcılar ve seriden ayrılmış
            // etkinlikler veritabanı tarafından silinir.
            _db.Events.Remove(item);
            await _db.SaveChangesAsync();

            if (item.ParentEventId is { } seriesId &&
                await _db.Events.FindAsync(seriesId) is { } series)
            {
                await RemoveSeriesIfEmptyAsync(series);
            }

            return;
        }

        var occurrence = ResolveOccurrence(item, scope, occurrenceDate);

        await using var transaction =
            await _db.Database.BeginTransactionAsync();

        if (scope == EventScope.This)
        {
            item.ExcludedDates = [.. item.ExcludedDates, occurrence.Date];
        }
        else
        {
            EndSeriesBefore(item, occurrence.Date);
            await DetachedAfter(item.Id, occurrence).ExecuteDeleteAsync();
        }

        await _db.SaveChangesAsync();
        await RemoveSeriesIfEmptyAsync(item);
        await transaction.CommitAsync();
    }

    // ---------------------------------------------------------------
    // Seri yardımcıları

    private static void EndSeriesBefore(CalendarEvent series, DateOnly date)
    {
        series.Recurrence!.Until = date.AddDays(-1);
        series.ExcludedDates =
            series.ExcludedDates.Where(x => x < date).ToList();
    }

    /// <summary>
    /// Seriden ayrılmış ve verilen tekrarla aynı anda
    /// veya sonra başlayan tekil etkinlikler.
    /// </summary>
    private IQueryable<CalendarEvent> DetachedAfter(
        int seriesId,
        Occurrence occurrence) =>
        _db.Events.Where(x =>
            x.ParentEventId == seriesId &&
            x.StartAtUtc >= occurrence.StartAtUtc);

    /// <summary>
    /// Gösterilecek tekrarı ve kendisinden ayrılmış etkinliği
    /// kalmayan seriyi veritabanından kaldırır.
    /// </summary>
    private async Task RemoveSeriesIfEmptyAsync(CalendarEvent series)
    {
        if (_recurrence.HasAnyOccurrence(series) ||
            await _db.Events.AnyAsync(x => x.ParentEventId == series.Id))
        {
            return;
        }

        _db.Events.Remove(series);
        await _db.SaveChangesAsync();
    }

    private int DayDelta(Occurrence occurrence, EventValues values) =>
        _recurrence.LocalDate(values.StartAtUtc).DayNumber
        - occurrence.Date.DayNumber;

    private Occurrence ResolveOccurrence(
        CalendarEvent item,
        EventScope scope,
        DateOnly? occurrenceDate)
    {
        if (occurrenceDate is { } date)
            return FindOccurrence(item, date);

        if (scope == EventScope.All)
        {
            return new Occurrence(
                _recurrence.LocalDate(item.StartAtUtc),
                item.StartAtUtc,
                item.EndAtUtc);
        }

        throw AppException.BadRequest(
            "Tekrarlayan etkinlikte işlem yapılacak tarih " +
            "(occurrenceDate) belirtilmelidir.");
    }

    private Occurrence FindOccurrence(CalendarEvent item, DateOnly date)
    {
        var occurrence = date.Year is < MinYear or > MaxYear
            ? null
            : _recurrence.Find(item, date);

        return occurrence
            ?? throw AppException.NotFound(
                "Serinin bu tarihte bir tekrarı bulunamadı.");
    }

    // ---------------------------------------------------------------
    // Sorgular

    private IQueryable<CalendarEvent> UserEvents(int userId) =>
        _db.Events
            .AsNoTracking()
            .Include(x => x.Calendar)
            .Include(x => x.Category)
            .Where(x => x.Calendar.UserId == userId);

    private async Task<CalendarEvent> FindTrackedAsync(int userId, int id) =>
        await _db.Events.FirstOrDefaultAsync(x =>
            x.Id == id && x.Calendar.UserId == userId)
        ?? throw AppException.NotFound(EventNotFound);

    // ---------------------------------------------------------------
    // Doğrulama

    /// <summary>Doğrulanmış ve UTC'ye çevrilmiş istek değerleri.</summary>
    private sealed record EventValues(
        string Title,
        string? Description,
        string? Location,
        DateTime StartAtUtc,
        DateTime EndAtUtc,
        bool IsAllDay,
        string? ColorHex,
        int? CalendarId,
        int? CategoryId,
        RecurrenceRule? Recurrence);

    private async Task<EventValues> ValidateAsync(
        int userId,
        EventRequest request)
    {
        // Boş olmadıkları model doğrulamasında denetlendi.
        var start = ToUtc(request.StartAtUtc!.Value);
        var end = ToUtc(request.EndAtUtc!.Value);

        EnsureSupportedYear(start);
        EnsureSupportedYear(end);

        if (end < start)
            throw AppException.BadRequest(
                "Bitiş zamanı başlangıç zamanından önce olamaz.");

        if (request.CalendarId is { } calendarId &&
            !await _db.Calendars.AnyAsync(x =>
                x.Id == calendarId && x.UserId == userId))
        {
            throw AppException.BadRequest("Takvim bulunamadı.");
        }

        if (request.CategoryId is { } categoryId &&
            !await _db.Categories.AnyAsync(x =>
                x.Id == categoryId &&
                (x.UserId == null || x.UserId == userId)))
        {
            throw AppException.BadRequest("Kategori bulunamadı.");
        }

        return new EventValues(
            request.Title.Trim(),
            NullIfEmpty(request.Description),
            NullIfEmpty(request.Location),
            start,
            end,
            request.IsAllDay,
            request.ColorHex?.ToUpperInvariant(),
            request.CalendarId,
            request.CategoryId,
            BuildRule(request.Recurrence, start, end));
    }

    private RecurrenceRule? BuildRule(
        RecurrenceDto? dto,
        DateTime start,
        DateTime end)
    {
        if (dto is null)
            return null;

        var startDate = _recurrence.LocalDate(start);

        if (dto.Until < startDate)
            throw AppException.BadRequest(
                "Tekrarın bitiş tarihi, etkinliğin başlangıcından önce olamaz.");

        if (dto.Until?.Year > MaxYear)
            throw AppException.BadRequest(
                $"Tekrar en geç {MaxYear} yılında bitebilir.");

        if (dto.Weekdays.Any(day => day is < 1 or > 7))
            throw AppException.BadRequest(
                "Tekrar günleri 1 (Pazartesi) ile 7 (Pazar) arasında olmalıdır.");

        var periodDays = dto.Interval * dto.Frequency switch
        {
            RecurrenceFrequency.Daily => 1,
            RecurrenceFrequency.Weekly => 7,
            RecurrenceFrequency.Monthly => 28,
            _ => 365
        };

        if ((end - start).TotalDays > periodDays)
            throw AppException.BadRequest(
                "Etkinliğin süresi, tekrar aralığından uzun olamaz.");

        var mask = 0;

        if (dto.Frequency == RecurrenceFrequency.Weekly)
        {
            mask = dto.Weekdays.Aggregate(
                RecurrenceService.WeekdayBit(startDate),
                (current, day) => current | (1 << (day - 1)));
        }

        return new RecurrenceRule
        {
            Frequency = dto.Frequency,
            Interval = dto.Interval,
            WeekdayMask = mask,
            Until = dto.Until
        };
    }

    private static void EnsureSupportedYear(DateTime value)
    {
        if (value.Year is < MinYear or > MaxYear)
            throw AppException.BadRequest(
                $"Tarih {MinYear} ile {MaxYear} yılları arasında olmalıdır.");
    }

    private static void Apply(CalendarEvent item, EventValues values)
    {
        item.Title = values.Title;
        item.Description = values.Description;
        item.Location = values.Location;
        item.StartAtUtc = values.StartAtUtc;
        item.EndAtUtc = values.EndAtUtc;
        item.IsAllDay = values.IsAllDay;
        item.ColorHex = values.ColorHex;
        item.CategoryId = values.CategoryId;
        item.Recurrence = values.Recurrence;

        if (values.CalendarId.HasValue)
            item.CalendarId = values.CalendarId.Value;
    }

    // ---------------------------------------------------------------
    // Dönüşümler

    private EventResponse ToResponse(
        CalendarEvent item,
        Occurrence? occurrence = null)
    {
        var date = occurrence?.Date
            ?? _recurrence.LocalDate(item.StartAtUtc);

        return new EventResponse(
            item.Id,
            item.Title,
            item.Description,
            item.Location,
            occurrence?.StartAtUtc ?? item.StartAtUtc,
            occurrence?.EndAtUtc ?? item.EndAtUtc,
            item.IsAllDay,
            item.ColorHex,
            item.CalendarId,
            item.Calendar.Name,
            item.Calendar.ColorHex,
            item.CategoryId,
            item.Category?.Name,
            item.Category?.ColorHex,
            item.Category?.IconKey,
            ToDto(item.Recurrence),
            item.Recurrence is null ? null : date);
    }

    private static RecurrenceDto? ToDto(RecurrenceRule? rule)
    {
        if (rule is null)
            return null;

        return new RecurrenceDto
        {
            Frequency = rule.Frequency,
            Interval = rule.Interval,
            Weekdays = Enumerable.Range(1, 7)
                .Where(day => (rule.WeekdayMask & (1 << (day - 1))) != 0)
                .ToList(),
            Until = rule.Until
        };
    }

    /// <summary>
    /// PostgreSQL "timestamp with time zone" sütunu yalnızca UTC kabul eder.
    /// Saat dilimi belirtilmemiş tarihler UTC kabul edilir.
    /// </summary>
    private static DateTime ToUtc(DateTime value) => value.Kind switch
    {
        DateTimeKind.Utc => value,
        DateTimeKind.Local => value.ToUniversalTime(),
        _ => DateTime.SpecifyKind(value, DateTimeKind.Utc)
    };

    private static string? NullIfEmpty(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}
