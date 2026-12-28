using System.ComponentModel.DataAnnotations;
using Takvim.Api.Infrastructure;

namespace Takvim.Api.DTOs.Events;

/// <summary>
/// Etkinlik oluşturma ve güncelleme isteği.
/// Tarihler ISO 8601 biçiminde (tercihen UTC, "Z" ekli) gönderilmelidir.
/// </summary>
public class EventRequest
{
    [Required(ErrorMessage = "Başlık boş olamaz.")]
    [MaxLength(200, ErrorMessage = "Başlık en fazla 200 karakter olabilir.")]
    public string Title { get; set; } = "";

    [MaxLength(2000, ErrorMessage = "Açıklama en fazla 2000 karakter olabilir.")]
    public string? Description { get; set; }

    [MaxLength(250, ErrorMessage = "Konum en fazla 250 karakter olabilir.")]
    public string? Location { get; set; }

    [Required(ErrorMessage = "Başlangıç zamanı gerekli.")]
    public DateTime? StartAtUtc { get; set; }

    [Required(ErrorMessage = "Bitiş zamanı gerekli.")]
    public DateTime? EndAtUtc { get; set; }

    public bool IsAllDay { get; set; }

    /// <summary>
    /// Etkinliğe özel renk. Boşsa kategori veya takvim rengi kullanılır.
    /// </summary>
    [ColorHex]
    public string? ColorHex { get; set; }

    /// <summary>
    /// Boş bırakılırsa yeni etkinlik varsayılan takvime eklenir,
    /// güncellemede mevcut takvim korunur.
    /// </summary>
    public int? CalendarId { get; set; }

    public int? CategoryId { get; set; }

    /// <summary>Boşsa etkinlik tekrarlanmaz.</summary>
    public RecurrenceDto? Recurrence { get; set; }

    /// <summary>
    /// Hatırlatıcılar: başlangıçtan kaç dakika önce (en fazla 5 adet).
    /// Boş liste hepsini kaldırır. Alan hiç gönderilmezse güncellemede
    /// mevcut hatırlatıcılar korunur.
    /// </summary>
    public List<int>? Reminders { get; set; }
}
