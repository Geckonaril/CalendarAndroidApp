using System.Linq.Expressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;
using Takvim.Api.DTOs.Categories;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;

namespace Takvim.Api.Controllers.Admin;

/// <summary>
/// Herkesin kullandığı hazır kategorilerin yönetimi.
/// Kullanıcıların kişisel kategorileri buradan görülmez.
/// </summary>
[ApiController]
[Authorize(Roles = UserRoles.Admin)]
[Route("api/admin/categories")]
[Produces("application/json")]
[ProducesResponseType(StatusCodes.Status401Unauthorized)]
[ProducesResponseType(StatusCodes.Status403Forbidden)]
public class AdminCategoriesController : ControllerBase
{
    private readonly AppDbContext _db;

    public AdminCategoriesController(AppDbContext db)
    {
        _db = db;
    }

    /// <summary>
    /// Hazır kategorileri, tüm kullanıcılardaki etkinlik
    /// sayılarıyla listeler.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<List<CategoryResponse>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<List<CategoryResponse>>> GetAll()
    {
        return Ok(await SystemCategories()
            .OrderBy(x => x.Id)
            .Select(ToResponse)
            .ToListAsync());
    }

    /// <summary>Tek bir hazır kategoriyi döner.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<CategoryResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<CategoryResponse>> GetById(int id)
    {
        return Ok(await LoadAsync(id));
    }

    /// <summary>Tüm kullanıcılara açık yeni kategori ekler.</summary>
    [HttpPost]
    [ProducesResponseType<CategoryResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<CategoryResponse>> Create(
        CategoryRequest request)
    {
        await EnsureNameIsFreeAsync(request.Name);

        var category = new Category();
        request.ApplyTo(category);

        _db.Categories.Add(category);
        await _db.SaveChangesAsync();

        return CreatedAtAction(
            nameof(GetById),
            new { id = category.Id },
            await LoadAsync(category.Id));
    }

    /// <summary>
    /// Hazır kategoriyi günceller; değişiklik tüm kullanıcılara yansır.
    /// </summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<CategoryResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<CategoryResponse>> Update(
        int id,
        CategoryRequest request)
    {
        var category = await FindAsync(id);

        await EnsureNameIsFreeAsync(request.Name, id);

        request.ApplyTo(category);
        await _db.SaveChangesAsync();

        return Ok(await LoadAsync(id));
    }

    /// <summary>
    /// Hazır kategoriyi siler. Kullanan etkinlikler silinmez,
    /// kategorisiz kalır.
    /// </summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Delete(int id)
    {
        _db.Categories.Remove(await FindAsync(id));
        await _db.SaveChangesAsync();

        return NoContent();
    }

    // ---------------------------------------------------------------

    private static readonly Expression<Func<Category, CategoryResponse>>
        ToResponse = x => new CategoryResponse(
            x.Id, x.Name, x.ColorHex, x.IconKey, true, x.Events.Count);

    private IQueryable<Category> SystemCategories() =>
        _db.Categories.Where(x => x.UserId == null);

    private async Task<CategoryResponse> LoadAsync(int id) =>
        await SystemCategories()
            .Where(x => x.Id == id)
            .Select(ToResponse)
            .FirstOrDefaultAsync()
        ?? throw CategoryNotFound();

    private async Task<Category> FindAsync(int id) =>
        await SystemCategories().FirstOrDefaultAsync(x => x.Id == id)
        ?? throw CategoryNotFound();

    private async Task EnsureNameIsFreeAsync(string name, int? exceptId = null)
    {
        var names = await SystemCategories()
            .Where(x => x.Id != exceptId)
            .Select(x => x.Name)
            .ToListAsync();

        if (names.Any(x => TurkishText.EqualsIgnoreCase(x, name)))
            throw AppException.Conflict(
                "Bu adda bir hazır kategori zaten var.");
    }

    private static AppException CategoryNotFound() =>
        AppException.NotFound("Kategori bulunamadı.");
}
