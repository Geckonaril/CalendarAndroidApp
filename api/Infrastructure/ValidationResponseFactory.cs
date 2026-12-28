using Microsoft.AspNetCore.Mvc;

namespace Takvim.Api.Infrastructure;

/// <summary>
/// Model doğrulama hatalarını diğer hatalarla aynı biçimde döndürür:
/// ilk hata "message" alanında, tamamı "errors" altında yer alır.
/// </summary>
public static class ValidationResponseFactory
{
    private const string UnreadableBody =
        "Gönderilen veri okunamadı. Alanların biçimini kontrol edin.";

    public static IActionResult Create(ActionContext context)
    {
        var errors = context.ModelState
            .Where(entry => entry.Value is { Errors.Count: > 0 })
            .ToDictionary(
                entry => entry.Key,
                entry => entry.Value!.Errors
                    .Select(error => error.ErrorMessage)
                    .ToArray());

        // "$" ile başlayan anahtarlar JSON'un kendisinin
        // çözümlenemediğini gösterir; mesajları İngilizce ve tekniktir.
        var unreadable = errors.Keys.Any(key => key.StartsWith('$'));

        var message = unreadable
            ? UnreadableBody
            : errors.Values.SelectMany(x => x).FirstOrDefault()
                ?? UnreadableBody;

        return new BadRequestObjectResult(new { message, errors });
    }
}
