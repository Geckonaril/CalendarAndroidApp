using System.Text.Json.Serialization;

namespace Takvim.Api.Models;

[JsonConverter(typeof(JsonStringEnumConverter<RecurrenceFrequency>))]
public enum RecurrenceFrequency
{
    Daily,
    Weekly,
    Monthly,
    Yearly
}

/// <summary>
/// Etkinliğin tekrar kuralı. iCalendar (RFC 5545) RRULE
/// tanımının uygulamada kullanılan alt kümesidir.
/// Events tablosunda ayrı sütunlar olarak saklanır.
/// </summary>
public class RecurrenceRule
{
    public RecurrenceFrequency Frequency { get; set; }

    /// <summary>Kaç günde / haftada / ayda / yılda bir.</summary>
    public int Interval { get; set; } = 1;

    /// <summary>
    /// Haftalık tekrarda seçili günler.
    /// Bit 0 = Pazartesi … bit 6 = Pazar. Diğer sıklıklarda 0'dır.
    /// </summary>
    public int WeekdayMask { get; set; }

    /// <summary>Son tekrar günü (dahil). Boşsa süresiz tekrarlar.</summary>
    public DateOnly? Until { get; set; }
}
