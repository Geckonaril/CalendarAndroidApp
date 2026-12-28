using System.Text.Json.Serialization;

namespace Takvim.Api.DTOs.Events;

/// <summary>
/// Tekrarlayan etkinliklerde değişikliğin kapsamı.
/// Tek seferlik etkinliklerde dikkate alınmaz.
/// </summary>
[JsonConverter(typeof(JsonStringEnumConverter<EventScope>))]
public enum EventScope
{
    /// <summary>Serinin tamamı.</summary>
    All,

    /// <summary>Yalnızca seçilen tekrar.</summary>
    This,

    /// <summary>Seçilen tekrar ve sonrakiler.</summary>
    Following
}
