namespace Takvim.Api.DTOs.Categories;

public record CategoryResponse(
    int Id,
    string Name,
    string ColorHex,
    string IconKey,
    bool IsSystem,
    int EventCount
);
