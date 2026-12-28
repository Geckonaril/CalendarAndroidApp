namespace Takvim.Api.DTOs;

/// <summary>Uzun bir listenin tek sayfası.</summary>
public record PagedResponse<T>(
    List<T> Items,
    int Page,
    int PageSize,
    int Total
);
