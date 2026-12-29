using Takvim.Api.Infrastructure;

namespace Takvim.Api.Tests;

/// <summary>Arama metni sadeleştirme ve istek tarihleri.</summary>
public class TextAndDateTests
{
    [Theory]
    [InlineData("İSTANBUL", "istanbul")]
    [InlineData("ISTANBUL", "istanbul")]
    [InlineData("ıstanbul", "istanbul")]
    [InlineData("Öğrenci Şöleni", "ogrenci soleni")]
    [InlineData("ÇÜNKÜ Âlim", "cunku alim")]
    public void Turkce_karakterler_sadelesir(string text, string expected)
    {
        Assert.Equal(expected, TurkishText.Fold(text));
    }

    [Fact]
    public void Sql_harf_tablosu_sadelestirmeyle_aynidir()
    {
        Assert.Equal(
            TurkishText.FoldedReplacements,
            TurkishText.Fold(TurkishText.FoldedLetters));
    }

    [Fact]
    public void Saat_dilimi_olmayan_tarih_utc_sayilir()
    {
        var value = RequestDates.ToUtc(new DateTime(2027, 1, 5, 9, 0, 0));

        Assert.Equal(DateTimeKind.Utc, value.Kind);
        Assert.Equal(9, value.Hour);
    }

    [Theory]
    [InlineData("1899-12-31")]
    [InlineData("2201-01-01")]
    public void Desteklenmeyen_yil_reddedilir(string date)
    {
        Assert.Throws<AppException>(
            () => RequestDates.ToUtc(DateTime.Parse(date)));
    }

    [Fact]
    public void Aralik_ters_veya_cok_uzun_olamaz()
    {
        var start = new DateTime(2027, 1, 1);

        Assert.Throws<AppException>(
            () => RequestDates.Range(start, start));
        Assert.Throws<AppException>(
            () => RequestDates.Range(
                start, start.AddDays(93), TimeSpan.FromDays(92)));

        RequestDates.Range(start, start.AddDays(92), TimeSpan.FromDays(92));
    }
}
