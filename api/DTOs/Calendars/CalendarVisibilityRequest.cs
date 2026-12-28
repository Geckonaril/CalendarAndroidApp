using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.DTOs.Calendars;

/// <summary>
/// Gösterilecek takvimlerin tam listesi.
/// Listede olmayan takvimler gizlenir.
/// </summary>
public class CalendarVisibilityRequest
{
    [Required(ErrorMessage = "Gösterilecek takvim listesi gerekli.")]
    public List<int> VisibleCalendarIds { get; set; } = [];
}
