namespace Takvim.Api.Models;

public class Calendar
{
    public int Id { get; set; }

    public string Name { get; set; } = string.Empty;

    public string? Description { get; set; }

    public string ColorHex { get; set; } = "#6655D9";

    /// <summary>Takvim listesinde işaretliyse etkinlikleri gösterilir.</summary>
    public bool IsVisible { get; set; } = true;

    /// <summary>
    /// Takvim seçilmeden eklenen etkinliklerin gittiği takvim.
    /// Her kullanıcının tam olarak bir varsayılan takvimi vardır.
    /// </summary>
    public bool IsDefault { get; set; }

    public int UserId { get; set; }

    public AppUser User { get; set; } = null!;

    public List<CalendarEvent> Events { get; set; } = [];
}
