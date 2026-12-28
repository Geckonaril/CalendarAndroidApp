using Takvim.Api.Models;

namespace Takvim.Api.Services;

/// <summary>
/// Bir serinin belirli bir güne düşen tekrarı. Date, tekrarın
/// uygulama saat dilimindeki başlangıç günüdür.
/// </summary>
public sealed record Occurrence(
    DateOnly Date,
    DateTime StartAtUtc,
    DateTime EndAtUtc);

/// <summary>
/// Tekrarlayan etkinlikleri istenen tarih aralığında açar.
/// Hesaplar yerel saate göre yapılır; böylece "her gün 09.00"
/// kuralı saat farkı değişse bile 09.00'da kalır.
/// </summary>
public class RecurrenceService
{
    private const string DefaultTimeZone = "Europe/Istanbul";

    private readonly TimeZoneInfo _zone;

    public RecurrenceService(IConfiguration config)
    {
        _zone = TimeZoneInfo.FindSystemTimeZoneById(
            config["Calendar:TimeZone"] ?? DefaultTimeZone);
    }

    // ---------------------------------------------------------------
    // Saat dilimi dönüşümleri

    public DateTime ToLocal(DateTime utc) =>
        TimeZoneInfo.ConvertTimeFromUtc(
            DateTime.SpecifyKind(utc, DateTimeKind.Utc), _zone);

    public DateTime ToUtc(DateTime local)
    {
        var value = DateTime.SpecifyKind(local, DateTimeKind.Unspecified);

        // Yaz saatine geçişte atlanan saatler bir saat ileri alınır.
        if (_zone.IsInvalidTime(value))
            value = value.AddHours(1);

        return TimeZoneInfo.ConvertTimeToUtc(value, _zone);
    }

    public DateOnly LocalDate(DateTime utc) =>
        DateOnly.FromDateTime(ToLocal(utc));

    // ---------------------------------------------------------------
    // Tekrarların açılması

    /// <summary>
    /// Etkinliğin [fromUtc, toUtc) aralığıyla kesişen
    /// tekrarlarını tarih sırasıyla döndürür.
    /// </summary>
    public IEnumerable<Occurrence> Expand(
        CalendarEvent item,
        DateTime fromUtc,
        DateTime toUtc)
    {
        if (item.Recurrence is null)
        {
            if (Overlaps(item.StartAtUtc, item.EndAtUtc, fromUtc, toUtc))
                yield return Single(item);

            yield break;
        }

        var (first, timeOfDay, duration) = Describe(item);

        // Uzun süren bir tekrar, aralıktan önce başlayıp aralığa taşabilir.
        var searchFrom = LocalDate(fromUtc)
            .AddDays(-(int)Math.Ceiling(duration.TotalDays) - 1);

        foreach (var date in Dates(item.Recurrence, first, searchFrom))
        {
            if (date > item.Recurrence.Until)
                yield break;

            var localStart = date.ToDateTime(timeOfDay);
            var startUtc = ToUtc(localStart);

            if (startUtc >= toUtc)
                yield break;

            if (item.ExcludedDates.Contains(date))
                continue;

            var endUtc = ToUtc(localStart + duration);

            if (Overlaps(startUtc, endUtc, fromUtc, toUtc))
                yield return new Occurrence(date, startUtc, endUtc);
        }
    }

    /// <summary>
    /// Serinin verilen gündeki tekrarını bulur;
    /// o gün tekrar yoksa null döner.
    /// </summary>
    public Occurrence? Find(CalendarEvent item, DateOnly date)
    {
        if (item.Recurrence is null)
        {
            var single = Single(item);
            return single.Date == date ? single : null;
        }

        var (first, timeOfDay, duration) = Describe(item);

        if (date < first ||
            date > item.Recurrence.Until ||
            item.ExcludedDates.Contains(date) ||
            Dates(item.Recurrence, first, date).First() != date)
        {
            return null;
        }

        var localStart = date.ToDateTime(timeOfDay);

        return new Occurrence(
            date,
            ToUtc(localStart),
            ToUtc(localStart + duration));
    }

    /// <summary>[fromUtc, toUtc) aralığına değen ilk tekrar.</summary>
    public Occurrence? FindFirst(
        CalendarEvent item,
        DateTime fromUtc,
        DateTime toUtc) =>
        Expand(item, fromUtc, toUtc).FirstOrDefault();

    /// <summary>
    /// [fromUtc, toUtc) aralığına değen ve <paramref name="endedByUtc"/>
    /// anına kadar bitmiş olan son tekrar.
    /// </summary>
    public Occurrence? FindLast(
        CalendarEvent item,
        DateTime fromUtc,
        DateTime toUtc,
        DateTime endedByUtc)
    {
        var earliest = item.StartAtUtc > fromUtc ? item.StartAtUtc : fromUtc;

        // Yıllar önce başlamış bir seriyi baştan açmamak için sondan
        // geriye doğru genişleyen aralıklarda aranır.
        for (var span = TimeSpan.FromDays(60); ; span *= 8)
        {
            var start = toUtc - earliest > span ? toUtc - span : earliest;

            var last = Expand(item, start, toUtc)
                .LastOrDefault(x => x.EndAtUtc <= endedByUtc);

            if (last is not null || start == earliest)
                return last;
        }
    }

    /// <summary>
    /// Bitiş tarihi olan bir seride gösterilecek tekrar kaldı mı?
    /// </summary>
    public bool HasAnyOccurrence(CalendarEvent item)
    {
        if (item.Recurrence?.Until is not { } until)
            return true;

        return Expand(
            item,
            item.StartAtUtc,
            ToUtc(until.AddDays(1).ToDateTime(TimeOnly.MinValue))).Any();
    }

    // ---------------------------------------------------------------
    // Serinin tamamı değiştirilirken kullanılan yardımcılar

    /// <summary>
    /// Bir tekrarın günü <paramref name="dayDelta"/> kadar kaydırıldığında
    /// serinin yeni başlangıç gününü hesaplar.
    /// </summary>
    public static DateOnly ShiftSeriesStart(
        DateOnly start,
        int dayDelta,
        RecurrenceRule rule)
    {
        if (rule.Frequency != RecurrenceFrequency.Weekly)
            return start.AddDays(dayDelta);

        // Haftalık seride gün seçimi kuralın içindedir; başlangıç,
        // kurala uyan ilk güne hizalanır.
        var date = start.AddDays(Math.Min(0, dayDelta));

        while ((rule.WeekdayMask & WeekdayBit(date)) == 0)
            date = date.AddDays(1);

        return date;
    }

    /// <summary>
    /// Seri kaydırıldığında, önceden çıkarılmış günleri de kaydırır.
    /// </summary>
    public static List<DateOnly> ShiftExcludedDates(
        IEnumerable<DateOnly> excluded,
        DateOnly movedDate,
        int dayDelta,
        RecurrenceFrequency frequency)
    {
        return excluded
            .Select(date =>
                frequency != RecurrenceFrequency.Weekly ||
                date.DayOfWeek == movedDate.DayOfWeek
                    ? date.AddDays(dayDelta)
                    : date)
            .Distinct()
            .Order()
            .ToList();
    }

    /// <summary>Günün maskedeki biti (bit 0 = Pazartesi).</summary>
    public static int WeekdayBit(DateOnly date) =>
        1 << (((int)date.DayOfWeek + 6) % 7);

    // ---------------------------------------------------------------

    private Occurrence Single(CalendarEvent item) =>
        new(LocalDate(item.StartAtUtc), item.StartAtUtc, item.EndAtUtc);

    private (DateOnly First, TimeOnly TimeOfDay, TimeSpan Duration)
        Describe(CalendarEvent item)
    {
        var start = ToLocal(item.StartAtUtc);
        var end = ToLocal(item.EndAtUtc);

        return (
            DateOnly.FromDateTime(start),
            TimeOnly.FromDateTime(start),
            end - start);
    }

    /// <summary>
    /// Aralığın başlangıcında biten etkinlik aralığa dahil değildir;
    /// süresi sıfır olan etkinlik ise başladığı anda sayılır.
    /// </summary>
    private static bool Overlaps(
        DateTime start,
        DateTime end,
        DateTime from,
        DateTime to) =>
        start < to && (end > from || start >= from);

    /// <summary>
    /// Kurala uyan günleri <paramref name="from"/> gününden başlayarak
    /// sonsuz bir dizi olarak üretir; durdurmak çağıranın görevidir.
    /// </summary>
    private static IEnumerable<DateOnly> Dates(
        RecurrenceRule rule,
        DateOnly first,
        DateOnly from)
    {
        if (from < first)
            from = first;

        var candidates = rule.Frequency switch
        {
            RecurrenceFrequency.Daily => DailyDates(rule, first, from),
            RecurrenceFrequency.Weekly => WeeklyDates(rule, first, from),
            RecurrenceFrequency.Monthly => MonthlyDates(rule, first, from),
            _ => YearlyDates(rule, first, from)
        };

        return candidates.SkipWhile(date => date < from);
    }

    private static IEnumerable<DateOnly> DailyDates(
        RecurrenceRule rule, DateOnly first, DateOnly from)
    {
        var step = (from.DayNumber - first.DayNumber) / rule.Interval;

        for (; ; step++)
            yield return first.AddDays(step * rule.Interval);
    }

    private static IEnumerable<DateOnly> WeeklyDates(
        RecurrenceRule rule, DateOnly first, DateOnly from)
    {
        // "2 haftada bir" gibi kurallarda haftalar Pazartesi başlar.
        var firstMonday = first.AddDays(-(((int)first.DayOfWeek + 6) % 7));
        var weeks = (from.DayNumber - firstMonday.DayNumber) / 7;

        for (var step = weeks / rule.Interval; ; step++)
        {
            var monday = firstMonday.AddDays(step * rule.Interval * 7);

            for (var day = 0; day < 7; day++)
            {
                if ((rule.WeekdayMask & (1 << day)) != 0)
                    yield return monday.AddDays(day);
            }
        }
    }

    private static IEnumerable<DateOnly> MonthlyDates(
        RecurrenceRule rule, DateOnly first, DateOnly from)
    {
        var months = (from.Year - first.Year) * 12
            + from.Month - first.Month;

        for (var step = months / rule.Interval; ; step++)
        {
            var month = new DateOnly(first.Year, first.Month, 1)
                .AddMonths(step * rule.Interval);

            // Ayın 31'i gibi günler, o günün olmadığı aylarda atlanır.
            if (first.Day <= DateTime.DaysInMonth(month.Year, month.Month))
                yield return month.AddDays(first.Day - 1);
        }
    }

    private static IEnumerable<DateOnly> YearlyDates(
        RecurrenceRule rule, DateOnly first, DateOnly from)
    {
        for (var step = (from.Year - first.Year) / rule.Interval; ; step++)
        {
            var year = first.Year + step * rule.Interval;

            // 29 Şubat yalnızca artık yıllarda tekrarlanır.
            if (first.Day <= DateTime.DaysInMonth(year, first.Month))
                yield return new DateOnly(year, first.Month, first.Day);
        }
    }
}
