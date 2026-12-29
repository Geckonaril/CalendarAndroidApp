using System.Globalization;
using System.Text;

namespace Takvim.Api.Infrastructure;

/// <summary>
/// Türkçe harf kurallarına göre metin karşılaştırma.
/// "İş" ile "iş" aynı, "ISI" ile "isi" farklı sayılır.
/// </summary>
public static class TurkishText
{
    private static readonly CultureInfo Turkish =
        CultureInfo.GetCultureInfo("tr-TR");

    private static readonly CompareInfo Comparer = Turkish.CompareInfo;

    /// <summary>
    /// <see cref="Fold"/> ile aynı sadeleştirmenin SQL karşılığında
    /// kullanılan harfler ve sırayla karşılıkları.
    /// </summary>
    public const string FoldedLetters = "İIıŞşĞğÜüÖöÇçÂâÎîÛû";

    public const string FoldedReplacements = "iiissgguuooccaaiiuu";

    public static bool EqualsIgnoreCase(string left, string right) =>
        Comparer.Compare(
            left.Trim(),
            right.Trim(),
            CompareOptions.IgnoreCase) == 0;

    /// <summary>
    /// Metni arama için sadeleştirir: küçük harfe çevirir ve Türkçe
    /// karakterleri karşılıklarına indirger. "İstanbul", "ISTANBUL"
    /// ve "ıstanbul" aynı metne dönüşür.
    /// </summary>
    public static string Fold(string text)
    {
        var result = new StringBuilder(text.Length);

        foreach (var c in text.ToLower(Turkish)
            .Normalize(NormalizationForm.FormD))
        {
            if (char.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark)
                result.Append(c == 'ı' ? 'i' : c);
        }

        return result.ToString();
    }
}
