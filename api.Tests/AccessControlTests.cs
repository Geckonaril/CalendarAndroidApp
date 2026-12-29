using System.Reflection;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Routing;
using Takvim.Api.Controllers;
using Takvim.Api.Models;

namespace Takvim.Api.Tests;

/// <summary>
/// Yetkilendirme özniteliklerinin unutulmasına karşı güvence:
/// yeni bir uç nokta eklendiğinde de geçerlidir.
/// </summary>
public class AccessControlTests
{
    private static readonly string[] PublicEndpoints =
    [
        "AuthController.Login",
        "AuthController.Register",
        "HealthController.Get"
    ];

    private static IEnumerable<(Type Controller, MethodInfo Action)> Actions() =>
        from controller in typeof(AuthController).Assembly.GetTypes()
        where controller.IsSubclassOf(typeof(ControllerBase)) &&
            !controller.IsAbstract
        from action in controller.GetMethods(
            BindingFlags.Public | BindingFlags.Instance | BindingFlags.DeclaredOnly)
        where action.GetCustomAttributes<HttpMethodAttribute>().Any()
        select (controller, action);

    [Fact]
    public void Yonetici_adreslerinin_hepsi_yonetici_rolu_ister()
    {
        var controllers = Actions()
            .Select(x => x.Controller)
            .Distinct()
            .Where(x => x.GetCustomAttribute<RouteAttribute>()!
                .Template.StartsWith("api/admin"))
            .ToList();

        Assert.NotEmpty(controllers);
        Assert.All(controllers, controller =>
        {
            Assert.Equal(
                UserRoles.Admin,
                controller.GetCustomAttribute<AuthorizeAttribute>()?.Roles);
            Assert.DoesNotContain(
                controller.GetMethods(),
                x => x.IsDefined(typeof(AllowAnonymousAttribute)));
        });
    }

    [Fact]
    public void Giris_istemeyen_adresler_yalnizca_bilinenlerdir()
    {
        var open = Actions()
            .Where(x =>
                x.Action.IsDefined(typeof(AllowAnonymousAttribute)) ||
                x.Controller.IsDefined(typeof(AllowAnonymousAttribute)))
            .Select(x => $"{x.Controller.Name}.{x.Action.Name}")
            .Order();

        Assert.Equal(PublicEndpoints, open);
    }
}
