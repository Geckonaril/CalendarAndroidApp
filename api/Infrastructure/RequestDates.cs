namespace Takvim.Api.Infrastructure;

/// <summary>
/// İstekle gelen tarihlerin ortak doğrulaması ve UTC'ye çevrilmesi.
/// </summary>
public static class RequestDates
{
    public const int MinYear = 1900;
    public const int MaxYear = 2200;

    /// <summary>Desteklenen en erken an.</summary>
    public static readonly DateTime Min =
        new(MinYear, 1, 1, 0, 0, 0, DateTimeKind.Utc);

    /// <summary>Desteklenen en geç an (hariç).</summary>
    public static readonly DateTime Max =
        new(MaxYear + 1, 1, 1, 0, 0, 0, DateTimeKind.Utc);

    /// <summary>
    /// PostgreSQL "timestamp with time zone" sütunu yalnızca UTC kabul eder.
    /// Saat dilimi belirtilmemiş tarihler UTC kabul edilir.
    /// </summary>
    public static DateTime ToUtc(DateTime value)
    {
        var utc = value.Kind switch
        {
            DateTimeKind.Utc => value,
            DateTimeKind.Local => value.ToUniversalTime(),
            _ => DateTime.SpecifyKind(value, DateTimeKind.Utc)
        };

        if (utc < Min || utc >= Max)
            throw AppException.BadRequest(
                $"Tarih {MinYear} ile {MaxYear} yılları arasında olmalıdır.");

        return utc;
    }

    /// <summary>Aralığı doğrular; bitiş anı aralığa dahil değildir.</summary>
    public static (DateTime FromUtc, DateTime ToUtc) Range(
        DateTime from,
        DateTime to,
        TimeSpan? maxLength = null)
    {
        var fromUtc = ToUtc(from);
        var toUtc = ToUtc(to);

        if (toUtc <= fromUtc)
            throw AppException.BadRequest(
                "Bitiş tarihi başlangıç tarihinden sonra olmalıdır.");

        if (toUtc - fromUtc > maxLength)
            throw AppException.BadRequest(
                $"Tek seferde en fazla {maxLength.Value.TotalDays:0} günlük " +
                "aralık listelenebilir.");

        return (fromUtc, toUtc);
    }
}
