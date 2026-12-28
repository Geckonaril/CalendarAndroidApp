using System.ComponentModel.DataAnnotations;

namespace Takvim.Api.Infrastructure;

/// <summary>"#RRGGBB" biçimindeki renk kodlarını doğrular.</summary>
public sealed class ColorHexAttribute : RegularExpressionAttribute
{
    public ColorHexAttribute()
        : base("^#[0-9A-Fa-f]{6}$")
    {
        ErrorMessage = "Renk #RRGGBB biçiminde olmalıdır.";
    }
}
