using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Account;

/// <summary>Hesap silme isteği; parola ile doğrulanır.</summary>
public class AccountDeletionRequest
{
    [Required(ErrorMessage = "Parola gerekli.")]
    public string Password { get; set; } = "";
}
