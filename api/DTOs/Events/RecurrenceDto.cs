using System.ComponentModel.DataAnnotations;
using Takvim.Api.Models;

namespace Takvim.Api.DTOs.Events;

/// <summary>Etkinliğin tekrar kuralı.</summary>
public class RecurrenceDto
{
    /// <summary>Daily, Weekly, Monthly veya Yearly.</summary>
    public RecurrenceFrequency Frequency { get; set; }

    /// <summary>Kaç günde / haftada / ayda / yılda bir.</summary>
    [Range(1, 99, ErrorMessage = "Tekrar aralığı 1 ile 99 arasında olmalıdır.")]
    public int Interval { get; set; } = 1;

    /// <summary>
    /// Haftalık tekrarda günler: 1 = Pazartesi … 7 = Pazar.
    /// Başlangıç günü listede yoksa otomatik eklenir.
    /// </summary>
    public List<int> Weekdays { get; set; } = [];

    /// <summary>Son tekrar günü (dahil). Boşsa süresiz tekrarlar.</summary>
    public DateOnly? Until { get; set; }
}
