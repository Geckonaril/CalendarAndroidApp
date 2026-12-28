using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Reminders;

/// <summary>Hatırlatıcı oluşturma ve güncelleme isteği.</summary>
public class ReminderRequest
{
    /// <summary>
    /// Başlangıçtan kaç dakika önce hatırlatılacağı. Tüm gün
    /// etkinliklerinde eksi değer aynı günün içini gösterir
    /// (-540 = aynı gün 09.00).
    /// </summary>
    [Required(ErrorMessage = "Hatırlatma zamanı gerekli.")]
    public int? MinutesBefore { get; set; }

    public bool IsEnabled { get; set; } = true;
}
