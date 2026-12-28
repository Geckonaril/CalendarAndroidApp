using System.ComponentModel.DataAnnotations;
using Takvim.Api.Infrastructure;

namespace Takvim.Api.DTOs.Calendars;

/// <summary>Takvim oluşturma ve güncelleme isteği.</summary>
public class CalendarRequest
{
    [Required(ErrorMessage = "Takvim adı gerekli.")]
    [MaxLength(100, ErrorMessage = "Takvim adı en fazla 100 karakter olabilir.")]
    public string Name { get; set; } = "";

    [MaxLength(500, ErrorMessage = "Açıklama en fazla 500 karakter olabilir.")]
    public string? Description { get; set; }

    [Required(ErrorMessage = "Takvim rengi gerekli."), ColorHex]
    public string ColorHex { get; set; } = "";

    /// <summary>
    /// true gönderilirse bu takvim varsayılan olur. Varsayılanı
    /// kaldırmak için başka bir takvimi varsayılan yapmak gerekir.
    /// </summary>
    public bool IsDefault { get; set; }
}
