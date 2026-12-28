namespace Takvim.Api.Models;

public class Category
{
    public int Id { get; set; }

    public string Name { get; set; } = string.Empty;

    public string ColorHex { get; set; } = "#4CAF50";

    /// <summary>Mobil uygulamadaki simgenin anahtarı (ör. "work").</summary>
    public string IconKey { get; set; } = "label";

    /// <summary>
    /// Boşsa herkesin kullanabildiği hazır kategoridir;
    /// doluysa yalnızca o kullanıcıya aittir.
    /// </summary>
    public int? UserId { get; set; }

    public AppUser? User { get; set; }

    public List<CalendarEvent> Events { get; set; } = [];
}
