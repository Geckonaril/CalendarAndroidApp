namespace Takvim.Api.Models;

public class CalendarEvent
{
    public int Id { get; set; }

    public string Title { get; set; } = string.Empty;

    public string? Description { get; set; }

    public string? Location { get; set; }

    public DateTime StartAtUtc { get; set; }

    public DateTime EndAtUtc { get; set; }

    public bool IsAllDay { get; set; }

    /// <summary>
    /// Etkinliğe özel renk. Boşsa kategori rengi,
    /// o da yoksa takvim rengi kullanılır.
    /// </summary>
    public string? ColorHex { get; set; }

    /// <summary>
    /// Tekrar kuralı. Boşsa etkinlik tek seferliktir;
    /// doluysa bu kayıt serinin tamamını temsil eder.
    /// </summary>
    public RecurrenceRule? Recurrence { get; set; }

    /// <summary>
    /// Seriden çıkarılan günler: "yalnızca bu etkinlik"
    /// seçeneğiyle silinen veya değiştirilen tekrarlar.
    /// </summary>
    public List<DateOnly> ExcludedDates { get; set; } = [];

    /// <summary>
    /// Bir seriden tek başına değiştirilerek ayrılan etkinliğin
    /// bağlı olduğu seri. Seri silinince bu kayıt da silinir.
    /// </summary>
    public int? ParentEventId { get; set; }

    public CalendarEvent? ParentEvent { get; set; }

    public int CalendarId { get; set; }

    public Calendar Calendar { get; set; } = null!;

    public int? CategoryId { get; set; }

    public Category? Category { get; set; }

    public List<Reminder> Reminders { get; set; } = [];
}
