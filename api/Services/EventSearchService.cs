using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Events;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>
/// Kullanıcının etkinliklerinde arama ve filtreleme.
/// </summary>
public class EventSearchService
{
    private readonly AppDbContext _db;
    private readonly RecurrenceService _recurrence;
    private readonly EventMapper _mapper;
    private readonly TimeProvider _clock;

    public EventSearchService(
        AppDbContext db,
        RecurrenceService recurrence,
        EventMapper mapper,
        TimeProvider clock)
    {
        _db = db;
        _recurrence = recurrence;
        _mapper = mapper;
        _clock = clock;
    }

    private sealed record Match(CalendarEvent Item, Occurrence Occurrence);

    /// <summary>
    /// Takvim ve kategori gibi ölçütler veritabanında uygulanır. Metin
    /// araması ve serilerin en yakın tekrarı bellekte hesaplanır: Türkçe
    /// harf eşleştirmesi ve tekrar kuralları SQL ile ifade edilemez.
    /// </summary>
    public async Task<EventSearchResponse> SearchAsync(
        int userId,
        EventSearchRequest request)
    {
        var (from, to) = ReadRange(request);

        var items = await Filter(_db.Events.OwnedBy(userId), request, from, to)
            .ToListAsync();

        var terms = SplitTerms(request.Q);

        if (terms.Length > 0)
            items = items.Where(item => Contains(item, terms)).ToList();

        var now = _clock.GetUtcNow().UtcDateTime;

        var upcoming = Find(items, item => now < to
            ? _recurrence.FindFirst(item, now > from ? now : from, to)
            : null);

        var past = Find(items, item => from < now
            ? _recurrence.FindLast(item, from, now < to ? now : to, now)
            : null);

        var results = request.Period == EventPeriod.Past
            ? past
                .OrderByDescending(x => x.Occurrence.StartAtUtc)
                .ThenByDescending(x => x.Item.Id)
            : upcoming
                .OrderBy(x => x.Occurrence.StartAtUtc)
                .ThenBy(x => x.Item.Id);

        return new EventSearchResponse(
            results
                .Skip((request.Page - 1) * request.PageSize)
                .Take(request.PageSize)
                .Select(x => _mapper.ToResponse(x.Item, x.Occurrence))
                .ToList(),
            request.Page,
            request.PageSize,
            upcoming.Count,
            past.Count);
    }

    private static (DateTime From, DateTime To) ReadRange(
        EventSearchRequest request)
    {
        var from = request.From is { } start
            ? RequestDates.ToUtc(start)
            : RequestDates.Min;

        var to = request.To is { } end
            ? RequestDates.ToUtc(end)
            : RequestDates.Max;

        if (to <= from)
            throw AppException.BadRequest(
                "Bitiş tarihi başlangıç tarihinden sonra olmalıdır.");

        return (from, to);
    }

    private static IQueryable<CalendarEvent> Filter(
        IQueryable<CalendarEvent> query,
        EventSearchRequest request,
        DateTime from,
        DateTime to)
    {
        query = query.Where(x =>
            x.StartAtUtc < to &&
            (x.Recurrence != null ||
             x.EndAtUtc > from || x.StartAtUtc >= from));

        if (request.CalendarId.Count > 0)
            query = query.Where(x => request.CalendarId.Contains(x.CalendarId));

        if (request.CategoryId.Count > 0)
            query = query.Where(x =>
                x.CategoryId != null &&
                request.CategoryId.Contains(x.CategoryId.Value));

        if (request.HasReminder)
            query = query.Where(x => x.Reminders.Any(r => r.IsEnabled));

        if (request.IsRecurring)
            query = query.Where(x => x.Recurrence != null);

        return query;
    }

    // ---------------------------------------------------------------
    // Metin araması

    private static string[] SplitTerms(string? text) =>
        TurkishText.Fold(text ?? "").Split(
            (char[]?)null,
            StringSplitOptions.RemoveEmptyEntries);

    /// <summary>Kelimelerin tümü geçmelidir; sıraları önemli değildir.</summary>
    private static bool Contains(CalendarEvent item, string[] terms)
    {
        var text = TurkishText.Fold(string.Join(
            '\n',
            item.Title,
            item.Location,
            item.Description,
            item.Category?.Name));

        return terms.All(text.Contains);
    }

    private static List<Match> Find(
        List<CalendarEvent> items,
        Func<CalendarEvent, Occurrence?> find)
    {
        var matches = new List<Match>();

        foreach (var item in items)
        {
            if (find(item) is { } occurrence)
                matches.Add(new Match(item, occurrence));
        }

        return matches;
    }
}
