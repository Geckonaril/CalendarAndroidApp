namespace Takvim.Api.Models;

/// <summary>
/// Yöneticinin tüm kullanıcılara gösterdiği duyuru.
/// </summary>
public class Announcement
{
    public int Id { get; set; }

    public string Title { get; set; } = string.Empty;

    public string Message { get; set; } = string.Empty;

    public DateTime CreatedAtUtc { get; set; }

    /// <summary>Bu andan sonra gösterilmez. Boşsa silinene kadar kalır.</summary>
    public DateTime? ExpiresAtUtc { get; set; }
}
