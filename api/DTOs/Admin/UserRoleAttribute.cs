using System.ComponentModel.DataAnnotations;
using Takvim.Api.Models;

namespace Takvim.Api.DTOs.Admin;

/// <summary>Değerin tanımlı rollerden biri olduğunu doğrular.</summary>
[AttributeUsage(AttributeTargets.Property)]
public sealed class UserRoleAttribute : ValidationAttribute
{
    public UserRoleAttribute()
        : base($"Rol {UserRoles.Admin} veya {UserRoles.User} olmalıdır.")
    {
    }

    public override bool IsValid(object? value) =>
        value is null or UserRoles.Admin or UserRoles.User;
}
