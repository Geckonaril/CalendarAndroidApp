using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Admin;

/// <summary>Kullanıcı listesinin arama ve filtre ölçütleri.</summary>
public class AdminUserQuery
{
    /// <summary>
    /// Ad veya e-postada aranır. Türkçe karakterler ve
    /// büyük/küçük harf fark etmez.
    /// </summary>
    [MaxLength(100, ErrorMessage = "Arama metni en fazla 100 karakter olabilir.")]
    public string? Q { get; set; }

    /// <summary>Admin veya User. Boşsa tüm roller.</summary>
    [UserRole]
    public string? Role { get; set; }

    /// <summary>false: yalnızca askıya alınmış hesaplar.</summary>
    public bool? IsActive { get; set; }

    [Range(1, 10_000, ErrorMessage = "Sayfa numarası 1 veya daha büyük olmalıdır.")]
    public int Page { get; set; } = 1;

    [Range(1, 100, ErrorMessage = "Sayfa boyutu 1 ile 100 arasında olmalıdır.")]
    public int PageSize { get; set; } = 30;
}
