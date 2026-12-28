using System.Linq.Expressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Categories;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Controllers;

/// <summary>
/// Etkinlik kategorileri. Hazır kategoriler herkes tarafından
/// kullanılır ama değiştirilemez; kullanıcılar kendi
/// kategorilerini ekleyip düzenleyebilir.
/// </summary>
[ApiController]
[Authorize]
[Route("api/categories")]
[Produces("application/json")]
public class CategoriesController : ControllerBase
{
    private const string CategoryNotFound = "Kategori bulunamadı.";

    private readonly AppDbContext _db;

    public CategoriesController(AppDbContext db)
    {
        _db = db;
    }

    /// <summary>Hazır kategorileri ve kullanıcının kategorilerini listeler.</summary>
    [HttpGet]
    [ProducesResponseType<List<CategoryResponse>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<CategoryResponse>>> GetAll()
    {
        var userId = User.GetUserId();

        var categories = await _db.Categories
            .AsNoTracking()
            .Where(x => x.UserId == null || x.UserId == userId)
            .OrderBy(x => x.UserId != null)
            .ThenBy(x => x.Id)
            .Select(ToResponse(userId))
            .ToListAsync();

        return Ok(categories);
    }

    /// <summary>Tek bir kategorinin bilgilerini döner.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<CategoryResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<CategoryResponse>> GetById(int id)
    {
        return Ok(await LoadAsync(User.GetUserId(), id));
    }

    /// <summary>Kullanıcıya özel yeni kategori oluşturur.</summary>
    [HttpPost]
    [ProducesResponseType<CategoryResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<CategoryResponse>> Create(
        CategoryRequest request)
    {
        var userId = User.GetUserId();

        await EnsureNameIsFreeAsync(userId, request.Name);

        var category = new Category { UserId = userId };
        Apply(category, request);

        _db.Categories.Add(category);
        await _db.SaveChangesAsync();

        return CreatedAtAction(
            nameof(GetById),
            new { id = category.Id },
            await LoadAsync(userId, category.Id));
    }

    /// <summary>Kullanıcının kendi kategorisini günceller.</summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<CategoryResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<CategoryResponse>> Update(
        int id,
        CategoryRequest request)
    {
        var userId = User.GetUserId();
        var category = await FindOwnAsync(userId, id);

        await EnsureNameIsFreeAsync(userId, request.Name, id);

        Apply(category, request);
        await _db.SaveChangesAsync();

        return Ok(await LoadAsync(userId, id));
    }

    /// <summary>
    /// Kullanıcının kendi kategorisini siler. Etkinlikler silinmez,
    /// yalnızca kategorileri boşalır.
    /// </summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        var category = await FindOwnAsync(User.GetUserId(), id);

        _db.Categories.Remove(category);
        await _db.SaveChangesAsync();

        return NoContent();
    }

    // ---------------------------------------------------------------

    // Hazır kategoriler ortak olduğu için yalnızca
    // kullanıcının kendi etkinlikleri sayılır.
    private static Expression<Func<Category, CategoryResponse>> ToResponse(
        int userId) =>
        x => new CategoryResponse(
            x.Id,
            x.Name,
            x.ColorHex,
            x.IconKey,
            x.UserId == null,
            x.Events.Count(e => e.Calendar.UserId == userId));

    private async Task<CategoryResponse> LoadAsync(int userId, int id) =>
        await _db.Categories
            .AsNoTracking()
            .Where(x => x.Id == id &&
                (x.UserId == null || x.UserId == userId))
            .Select(ToResponse(userId))
            .FirstOrDefaultAsync()
        ?? throw AppException.NotFound(CategoryNotFound);

    /// <summary>
    /// Yalnızca kullanıcının kendi kategorisini bulur; hazır
    /// kategoriler ve başkalarının kategorileri 404 döner.
    /// </summary>
    private async Task<Category> FindOwnAsync(int userId, int id) =>
        await _db.Categories.FirstOrDefaultAsync(x =>
            x.Id == id && x.UserId == userId)
        ?? throw AppException.NotFound(CategoryNotFound);

    private async Task EnsureNameIsFreeAsync(
        int userId,
        string name,
        int? exceptId = null)
    {
        var names = await _db.Categories
            .Where(x => (x.UserId == null || x.UserId == userId) &&
                x.Id != exceptId)
            .Select(x => x.Name)
            .ToListAsync();

        if (names.Any(x => TurkishText.EqualsIgnoreCase(x, name)))
            throw AppException.Conflict("Bu adda bir kategori zaten var.");
    }

    private static void Apply(Category category, CategoryRequest request)
    {
        category.Name = request.Name.Trim();
        category.ColorHex = request.ColorHex.ToUpperInvariant();
        category.IconKey = request.IconKey;
    }
}
