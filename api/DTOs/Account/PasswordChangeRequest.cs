using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Account;

/// <summary>Parola değiştirme isteği.</summary>
public class PasswordChangeRequest
{
    [Required(ErrorMessage = "Mevcut parola gerekli.")]
    public string CurrentPassword { get; set; } = "";

    [Required(ErrorMessage = "Yeni parola gerekli.")]
    [StringLength(128, MinimumLength = 10,
        ErrorMessage = "Parola 10 ile 128 karakter arasında olmalıdır.")]
    public string NewPassword { get; set; } = "";
}
