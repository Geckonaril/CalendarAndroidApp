using System.Net.Sockets;
using Microsoft.AspNetCore.Diagnostics;
using Npgsql;

namespace Takvim.Api.Infrastructure;

/// <summary>
/// Tüm hataları mobil uygulamanın beklediği
/// { "message": "..." } biçiminde döndürür.
/// </summary>
public sealed class ApiExceptionHandler : IExceptionHandler
{
    private readonly ILogger<ApiExceptionHandler> _logger;

    public ApiExceptionHandler(ILogger<ApiExceptionHandler> logger)
    {
        _logger = logger;
    }

    public async ValueTask<bool> TryHandleAsync(
        HttpContext context,
        Exception exception,
        CancellationToken cancellationToken)
    {
        // İstemci bağlantıyı kapattıysa yanıt yazmaya gerek yok.
        if (context.RequestAborted.IsCancellationRequested)
            return true;

        var (status, message) = exception switch
        {
            AppException app =>
                (app.StatusCode, app.Message),

            UnauthorizedAccessException =>
                (StatusCodes.Status401Unauthorized,
                    "Oturum bilgisi okunamadı. Lütfen yeniden giriş yapın."),

            _ when exception.GetBaseException() is SocketException ||
                exception.GetBaseException() is NpgsqlException
                    { IsTransient: true } =>
                (StatusCodes.Status503ServiceUnavailable,
                    "Veritabanına şu anda ulaşılamıyor. " +
                    "Biraz sonra yeniden deneyin."),

            _ => (StatusCodes.Status500InternalServerError,
                "Sunucuda beklenmeyen bir hata oluştu.")
        };

        if (status >= StatusCodes.Status500InternalServerError)
        {
            _logger.LogError(
                exception,
                "İşlenmeyen hata: {Method} {Path}",
                context.Request.Method,
                context.Request.Path);
        }

        context.Response.StatusCode = status;

        await context.Response.WriteAsJsonAsync(
            new { message },
            cancellationToken);

        return true;
    }
}
