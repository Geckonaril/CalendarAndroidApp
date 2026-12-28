namespace Takvim.Api.DTOs.Events;

/// <summary>
/// Arama sonucunun bir sayfası. Seriler tek kayıt olarak, istenen
/// dönemdeki en yakın tekrarıyla yer alır. İki dönemin de toplamı
/// döner; böylece istemci diğer dönemde sonuç olduğunu gösterebilir.
/// </summary>
public record EventSearchResponse(
    List<EventResponse> Items,
    int Page,
    int PageSize,
    int UpcomingCount,
    int PastCount
);
