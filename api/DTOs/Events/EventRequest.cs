using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Events;

/// <summary>
/// Etkinlik oluşturma ve güncelleme isteği.
/// Tarihler ISO 8601 biçiminde (tercihen UTC, "Z" ekli) gönderilmelidir.
/// </summary>
public class EventRequest
{
    [Required, StringLength(200, MinimumLength = 1)]
    public string Title { get; set; } = "";

    [MaxLength(2000)]
    public string? Description { get; set; }

    [MaxLength(250)]
    public string? Location { get; set; }

    [Required]
    public DateTime StartAtUtc { get; set; }

    [Required]
    public DateTime EndAtUtc { get; set; }

    public bool IsAllDay { get; set; }

    /// <summary>
    /// Boş bırakılırsa kullanıcının varsayılan takvimi kullanılır.
    /// </summary>
    public int? CalendarId { get; set; }

    public int? CategoryId { get; set; }
}
