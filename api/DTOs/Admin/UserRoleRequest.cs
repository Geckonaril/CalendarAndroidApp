using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Admin;

/// <summary>Kullanıcının rolünü değiştirme isteği.</summary>
public class UserRoleRequest
{
    /// <summary>Admin veya User.</summary>
    [Required(ErrorMessage = "Rol gerekli."), UserRole]
    public string? Role { get; set; }
}
