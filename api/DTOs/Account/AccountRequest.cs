using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Account;

/// <summary>Kullanıcının kendi bilgilerini güncelleme isteği.</summary>
public class AccountRequest
{
    [Required(ErrorMessage = "Ad gerekli.")]
    [StringLength(100, MinimumLength = 2,
        ErrorMessage = "Ad 2 ile 100 karakter arasında olmalıdır.")]
    public string Name { get; set; } = "";
}
