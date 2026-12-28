namespace Takvim.Api.Infrastructure;

/// <summary>
/// İstemciye belirli bir HTTP koduyla ve Türkçe mesajla
/// dönülecek, beklenen iş kuralı hataları.
/// </summary>
public class AppException : Exception
{
    public int StatusCode { get; }

    private AppException(int statusCode, string message)
        : base(message)
    {
        StatusCode = statusCode;
    }

    public static AppException BadRequest(string message) =>
        new(StatusCodes.Status400BadRequest, message);

    public static AppException Forbidden(string message) =>
        new(StatusCodes.Status403Forbidden, message);

    public static AppException NotFound(string message) =>
        new(StatusCodes.Status404NotFound, message);

    public static AppException Conflict(string message) =>
        new(StatusCodes.Status409Conflict, message);
}
