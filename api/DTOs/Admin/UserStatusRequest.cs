using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Admin;

/// <summary>Hesabı askıya alma veya yeniden açma isteği.</summary>
public class UserStatusRequest
{
    /// <summary>false: hesap askıya alınır.</summary>
    [Required(ErrorMessage = "Hesap durumu gerekli.")]
    public bool? IsActive { get; set; }
}
