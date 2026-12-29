
namespace Takvim.Api.Models;

public class AppUser
{
    public int Id { get; set; }

    public string Name { get; set; } = string.Empty;

    public string Email { get; set; } = string.Empty;

    public string PasswordHash { get; set; } = string.Empty;

    /// <summary><see cref="UserRoles"/> içindeki rollerden biri.</summary>
    public string Role { get; set; } = UserRoles.User;

    /// <summary>
    /// Yönetici hesabı askıya aldıysa false. Kullanıcı giriş yapamaz,
    /// verileri korunur.
    /// </summary>
    public bool IsActive { get; set; } = true;

    /// <summary>
    /// Parola değiştikçe artar. Eski sürümle verilmiş tokenlar
    /// geçersiz sayılır.
    /// </summary>
    public int TokenVersion { get; set; }

    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    /// <summary>Son başarılı giriş; bu bilgi eklenmeden öncekilerde boştur.</summary>
    public DateTime? LastLoginAtUtc { get; set; }

    public List<Calendar> Calendars { get; set; } = [];
}
