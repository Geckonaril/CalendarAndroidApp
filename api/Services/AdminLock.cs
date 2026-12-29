using Microsoft.EntityFrameworkCore;
using Takvim.Api.Data;

namespace Takvim.Api.Services;

/// <summary>
/// Yönetici sayısını azaltabilecek işlemleri sıraya koyar. Kilit,
/// içinde bulunulan veritabanı işlemi bitince kendiliğinden bırakılır.
/// </summary>
public static class AdminLock
{
    private const long Key = 4587_07;

    public static Task AcquireAsync(AppDbContext db) =>
        db.Database.ExecuteSqlAsync(
            $"SELECT pg_advisory_xact_lock({Key})");
}
