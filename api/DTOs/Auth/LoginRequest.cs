
using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Auth;

public class LoginRequest
{
    [Required(ErrorMessage = "E-posta gerekli.")]
    [EmailAddress(ErrorMessage = "Geçerli bir e-posta adresi girin.")]
    public string Email { get; set; } = "";

    [Required(ErrorMessage = "Parola gerekli.")]
    public string Password { get; set; } = "";
}
