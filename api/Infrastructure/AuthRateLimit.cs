using System.Threading.RateLimiting;

namespace Takvim.Api.Infrastructure;

/// <summary>
/// Giriş ve kayıt isteklerini IP adresi başına sınırlar;
/// parola deneme saldırılarını yavaşlatır.
/// </summary>
public static class AuthRateLimit
{
    public const string Policy = "auth";

    private const int DefaultAttemptsPerMinute = 10;

    public static IServiceCollection AddAuthRateLimit(
        this IServiceCollection services,
        IConfiguration config)
    {
        var limit = config.GetValue(
            "Auth:AttemptsPerMinute", DefaultAttemptsPerMinute);

        return services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;

            options.AddPolicy(Policy, context =>
                RateLimitPartition.GetFixedWindowLimiter(
                    context.Connection.RemoteIpAddress?.ToString() ?? "",
                    _ => new FixedWindowRateLimiterOptions
                    {
                        PermitLimit = limit,
                        Window = TimeSpan.FromMinutes(1)
                    }));

            options.OnRejected = async (context, cancellationToken) =>
                await context.HttpContext.Response.WriteAsJsonAsync(
                    new
                    {
                        message = "Çok fazla deneme yapıldı. " +
                            "Bir dakika sonra yeniden deneyin."
                    },
                    cancellationToken);
        });
    }
}
