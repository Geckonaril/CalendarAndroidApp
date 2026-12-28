
using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Auth;

public class RegisterRequest
{
    [Required(ErrorMessage = "Ad gerekli.")]
    [StringLength(100, MinimumLength = 2,
        ErrorMessage = "Ad 2 ile 100 karakter arasında olmalıdır.")]
    public string Name { get; set; } = "";

    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta adresi girin.")]
    [MaxLength(254, ErrorMessage = "E-posta en fazla 254 karakter olabilir.")]
    public string Email { get; set; } = "";

    [Required(ErrorMessage = "Parola gerekli.")]
    [StringLength(128, MinimumLength = 10,
        ErrorMessage = "Parola 10 ile 128 karakter arasında olmalıdır.")]
    public string Password { get; set; } = "";
}
