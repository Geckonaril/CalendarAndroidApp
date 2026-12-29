
using System.Net.Sockets;
using System.Text;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Npgsql;
using Takvim.Api.Data;
using Takvim.Api.Infrastructure;
using Takvim.Api.Models;
using Takvim.Api.Services;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers(options =>
{
    // Adres satırındaki hatalı değerler (ör. from=abc) için Türkçe mesaj.
    var messages = options.ModelBindingMessageProvider;

    messages.SetAttemptedValueIsInvalidAccessor(
        (value, field) => $"'{value}' değeri {field} için geçerli değil.");
    messages.SetNonPropertyAttemptedValueIsInvalidAccessor(
        value => $"'{value}' geçerli bir değer değil.");
    messages.SetValueIsInvalidAccessor(
        value => $"'{value}' geçerli bir değer değil.");
});

// Etkinlik listeleri çok yinelenen metin içerir; sıkıştırınca
// telefona giden veri belirgin biçimde azalır.
builder.Services.AddResponseCompression(options =>
    options.EnableForHttps = true);

// Tüm hatalar { "message": "..." } biçiminde döner.
builder.Services.AddProblemDetails();
builder.Services.AddExceptionHandler<ApiExceptionHandler>();
builder.Services.Configure<ApiBehaviorOptions>(options =>
    options.InvalidModelStateResponseFactory =
        ValidationResponseFactory.Create);

builder.Services.AddOpenApi(options =>
{
    options.AddDocumentTransformer<BearerSecuritySchemeTransformer>();
});

var connectionString =
    builder.Configuration.GetConnectionString(
        "DefaultConnection")
    ?? throw new InvalidOperationException(
        "Veritabanı bağlantısı bulunamadı.");

builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseNpgsql(connectionString));

builder.Services.AddScoped<
    IPasswordHasher<AppUser>,
    PasswordHasher<AppUser>>();

builder.Services.AddScoped<JwtTokenService>();
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddSingleton<RecurrenceService>();
builder.Services.AddSingleton<EventMapper>();
builder.Services.AddScoped<CalendarService>();
builder.Services.AddScoped<EventService>();
builder.Services.AddScoped<EventSearchService>();
builder.Services.AddScoped<ReminderService>();
builder.Services.AddScoped<AccountService>();
builder.Services.AddScoped<AdminUserService>();
builder.Services.AddScoped<AnnouncementService>();
builder.Services.AddScoped<SessionEvents>();
builder.Services.AddAuthRateLimit(builder.Configuration);

var jwtKey = builder.Configuration["Jwt:Key"]
    ?? throw new InvalidOperationException(
        "JWT anahtarı bulunamadı.");

if (Encoding.UTF8.GetByteCount(jwtKey) < 32)
    throw new InvalidOperationException(
        "JWT anahtarı en az 32 bayt olmalı.");

var issuer = builder.Configuration["Jwt:Issuer"]
    ?? throw new InvalidOperationException(
        "JWT issuer bulunamadı.");

var audience = builder.Configuration["Jwt:Audience"]
    ?? throw new InvalidOperationException(
        "JWT audience bulunamadı.");

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        // Her istekte hesabın güncel durumu ve rolü denetlenir.
        options.EventsType = typeof(SessionEvents);

        options.TokenValidationParameters =
            new TokenValidationParameters
            {
                ValidateIssuer = true,
                ValidateAudience = true,
                ValidateLifetime = true,
                ValidateIssuerSigningKey = true,

                ValidIssuer = issuer,
                ValidAudience = audience,

                IssuerSigningKey =
                    new SymmetricSecurityKey(
                        Encoding.UTF8.GetBytes(jwtKey)),

                NameClaimType =
                    System.Security.Claims.ClaimTypes.Name,

                RoleClaimType =
                    System.Security.Claims.ClaimTypes.Role,

                ClockSkew = TimeSpan.FromSeconds(30)
            };
    });

// Özellikle [AllowAnonymous] denmeyen her uç nokta giriş ister;
// unutulan bir öznitelik erişimi açık bırakmaz.
builder.Services.AddAuthorizationBuilder()
    .SetFallbackPolicy(new AuthorizationPolicyBuilder()
        .RequireAuthenticatedUser()
        .Build());

var app = builder.Build();

app.UseResponseCompression();
app.UseExceptionHandler();

if (app.Environment.IsDevelopment())
{
    // Geliştirme ortamında bekleyen migration'lar
    // API açılırken veritabanına uygulanır.
    try
    {
        await using var scope = app.Services.CreateAsyncScope();

        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        await db.Database.MigrateAsync();
        await AdminBootstrap.RunAsync(db, app.Configuration, app.Logger);
    }
    catch (Exception error)
        when (error.GetBaseException() is NpgsqlException or SocketException)
    {
        app.Logger.LogCritical(
            "Veritabanına bağlanılamadı. PostgreSQL'in çalıştığını ve " +
            "user-secrets içindeki bağlantı bilgisini kontrol edin. " +
            "Ayrıntı: {Message}",
            error.GetBaseException().Message);

        Environment.ExitCode = 1;
        return;
    }

    app.MapOpenApi().AllowAnonymous();

    // Swagger arayüzü: http://localhost:5080/swagger
    app.UseSwaggerUI(options =>
    {
        options.SwaggerEndpoint("/openapi/v1.json", "Takvim+ API v1");
        options.DocumentTitle = "Takvim+ API";
    });
}

app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

app.Run();
