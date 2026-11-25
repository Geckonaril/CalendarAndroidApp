using Microsoft.AspNetCore.OpenApi;
using Microsoft.OpenApi;

namespace Takvim.Api.Services;

/// <summary>
/// OpenAPI belgesine JWT Bearer güvenlik şemasını ekler.
/// Böylece Swagger arayüzündeki "Authorize" düğmesiyle
/// token girilerek korumalı uç noktalar test edilebilir.
/// </summary>
internal sealed class BearerSecuritySchemeTransformer
    : IOpenApiDocumentTransformer
{
    private const string SchemeName = "Bearer";

    public Task TransformAsync(
        OpenApiDocument document,
        OpenApiDocumentTransformerContext context,
        CancellationToken cancellationToken)
    {
        document.Info.Title = "Takvim+ API";
        document.Info.Description =
            "Takvim+ mobil uygulaması için ASP.NET Core Web API. " +
            "Korumalı uç noktaları denemek için önce /api/auth/login ile " +
            "token alın, ardından Authorize düğmesine yapıştırın.";

        document.Components ??= new OpenApiComponents();
        document.Components.SecuritySchemes ??=
            new Dictionary<string, IOpenApiSecurityScheme>();

        document.Components.SecuritySchemes[SchemeName] =
            new OpenApiSecurityScheme
            {
                Type = SecuritySchemeType.Http,
                Scheme = "bearer",
                BearerFormat = "JWT",
                In = ParameterLocation.Header,
                Description = "Giriş yanıtındaki token değeri"
            };

        document.Security ??= [];
        document.Security.Add(new OpenApiSecurityRequirement
        {
            [new OpenApiSecuritySchemeReference(SchemeName, document)] = []
        });

        return Task.CompletedTask;
    }
}
