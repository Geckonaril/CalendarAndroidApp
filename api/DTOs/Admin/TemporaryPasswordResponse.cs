namespace Takvim.Api.DTOs.Admin;

/// <summary>
/// Yöneticinin kullanıcıya ileteceği geçici parola. Yalnızca bu
/// yanıtta görünür; veritabanında karması saklanır.
/// </summary>
public record TemporaryPasswordResponse(string Password);
