using System.Globalization;

namespace Takvim.Api.Infrastructure;

/// <summary>
/// Türkçe harf kurallarına göre metin karşılaştırma.
/// "İş" ile "iş" aynı, "ISI" ile "isi" farklı sayılır.
/// </summary>
public static class TurkishText
{
    private static readonly CompareInfo Comparer =
        CultureInfo.GetCultureInfo("tr-TR").CompareInfo;

    public static bool EqualsIgnoreCase(string left, string right) =>
        Comparer.Compare(
            left.Trim(),
            right.Trim(),
            CompareOptions.IgnoreCase) == 0;
}
