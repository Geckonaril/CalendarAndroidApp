using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Announcements;

/// <summary>Duyuru yayınlama ve düzenleme isteği.</summary>
public class AnnouncementRequest
{
    [Required(ErrorMessage = "Duyuru başlığı gerekli.")]
    [MaxLength(120, ErrorMessage = "Başlık en fazla 120 karakter olabilir.")]
    public string Title { get; set; } = "";

    [Required(ErrorMessage = "Duyuru metni gerekli.")]
    [MaxLength(1000, ErrorMessage = "Metin en fazla 1000 karakter olabilir.")]
    public string Message { get; set; } = "";

    /// <summary>Bu andan sonra gösterilmez. Boşsa süresizdir.</summary>
    public DateTime? ExpiresAtUtc { get; set; }
}
