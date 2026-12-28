using System.ComponentModel.DataAnnotations;
using System.Text.Json.Serialization;

namespace Takvim.Api.DTOs.Events;

/// <summary>Aramanın baktığı dönem.</summary>
[JsonConverter(typeof(JsonStringEnumConverter<EventPeriod>))]
public enum EventPeriod
{
    /// <summary>Süren ve gelecek etkinlikler; en yakın olan önce.</summary>
    Upcoming,

    /// <summary>Bitmiş etkinlikler; en yeni olan önce.</summary>
    Past
}

/// <summary>
/// Etkinlik arama ve filtreleme ölçütleri. Verilen tüm
/// ölçütleri birlikte karşılayan etkinlikler döner.
/// </summary>
public class EventSearchRequest
{
    /// <summary>
    /// Başlık, konum, açıklama ve kategori adında aranır. Türkçe
    /// karakterler ve büyük/küçük harf fark etmez.
    /// </summary>
    [MaxLength(100, ErrorMessage = "Arama metni en fazla 100 karakter olabilir.")]
    public string? Q { get; set; }

    public EventPeriod Period { get; set; } = EventPeriod.Upcoming;

    /// <summary>Birden çok takvim için parametre yinelenir.</summary>
    public List<int> CalendarId { get; set; } = [];

    /// <summary>Birden çok kategori için parametre yinelenir.</summary>
    public List<int> CategoryId { get; set; } = [];

    /// <summary>Bu andan itibaren (dahil).</summary>
    public DateTime? From { get; set; }

    /// <summary>Bu ana kadar (hariç).</summary>
    public DateTime? To { get; set; }

    /// <summary>true: yalnızca açık hatırlatıcısı olan etkinlikler.</summary>
    public bool HasReminder { get; set; }

    /// <summary>true: yalnızca tekrarlayan etkinlikler.</summary>
    public bool IsRecurring { get; set; }

    [Range(1, 10_000, ErrorMessage = "Sayfa numarası 1 veya daha büyük olmalıdır.")]
    public int Page { get; set; } = 1;

    [Range(1, 100, ErrorMessage = "Sayfa boyutu 1 ile 100 arasında olmalıdır.")]
    public int PageSize { get; set; } = 30;
}
