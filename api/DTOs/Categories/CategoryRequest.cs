using System.ComponentModel.DataAnnotations;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.DTOs.Categories;

/// <summary>Kategori oluşturma ve güncelleme isteği.</summary>
public class CategoryRequest
{
    [Required(ErrorMessage = "Kategori adı gerekli.")]
    [MaxLength(80, ErrorMessage = "Kategori adı en fazla 80 karakter olabilir.")]
    public string Name { get; set; } = "";

    [Required(ErrorMessage = "Kategori rengi gerekli."), ColorHex]
    public string ColorHex { get; set; } = "";

    /// <summary>Küçük harf, rakam ve alt çizgiden oluşan simge anahtarı.</summary>
    [Required(ErrorMessage = "Kategori simgesi gerekli.")]
    [RegularExpression("^[a-z0-9_]{1,40}$",
        ErrorMessage = "Kategori simgesi geçersiz.")]
    public string IconKey { get; set; } = "label";

    public void ApplyTo(Category category)
    {
        category.Name = Name.Trim();
        category.ColorHex = ColorHex.ToUpperInvariant();
        category.IconKey = IconKey;
    }
}
