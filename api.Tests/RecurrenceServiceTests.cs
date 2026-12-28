using Microsoft.Extensions.Configuration;
using Takvim.Api.Models;
using Takvim.Api.Services;

namespace Takvim.Api.Tests;

/// <summary>
/// Tekrar kurallarının açılması. Saatler Türkiye saatiyle verilir;
/// servis bunları UTC olarak saklar ve döndürür.
/// </summary>
public class RecurrenceServiceTests
{
    private readonly RecurrenceService _service =
        new(new ConfigurationBuilder().Build());

    // 1 = Pazartesi … 7 = Pazar
    private static int Mask(params int[] days) =>
        days.Aggregate(0, (mask, day) => mask | (1 << (day - 1)));

    private CalendarEvent Series(
        string start,
        string end,
        RecurrenceFrequency frequency,
        int interval = 1,
        int mask = 0,
        string? until = null) => new()
    {
        Title = "Seri",
        StartAtUtc = _service.ToUtc(DateTime.Parse(start)),
        EndAtUtc = _service.ToUtc(DateTime.Parse(end)),
        Recurrence = new RecurrenceRule
        {
            Frequency = frequency,
            Interval = interval,
            WeekdayMask = mask,
            Until = until is null ? null : DateOnly.Parse(until)
        }
    };

    /// <summary>[from, to) gün aralığındaki tekrarların günleri.</summary>
    private string[] Days(CalendarEvent item, string from, string to) =>
        _service
            .Expand(
                item,
                _service.ToUtc(DateTime.Parse(from)),
                _service.ToUtc(DateTime.Parse(to)))
            .Select(x => x.Date.ToString("yyyy-MM-dd"))
            .ToArray();

    [Fact]
    public void Gunluk_tekrar_araligi_ve_bitis_gununu_dahil_eder()
    {
        var item = Series("2027-02-01 09:00", "2027-02-01 10:00",
            RecurrenceFrequency.Daily, interval: 3, until: "2027-02-10");

        Assert.Equal(
            ["2027-02-01", "2027-02-04", "2027-02-07", "2027-02-10"],
            Days(item, "2027-01-01", "2027-03-01"));
    }

    [Fact]
    public void Haftalik_tekrar_secili_gunlere_acilir()
    {
        // 3 Mart 2027 Çarşamba
        var item = Series("2027-03-03 13:30", "2027-03-03 15:00",
            RecurrenceFrequency.Weekly, mask: Mask(1, 3, 5));

        Assert.Equal(
            ["2027-03-03", "2027-03-05", "2027-03-08", "2027-03-10"],
            Days(item, "2027-03-01", "2027-03-12"));
    }

    [Fact]
    public void Iki_haftalik_tekrarda_hafta_pazartesi_baslar()
    {
        // 5 Mart 2027 Cuma; seçili Pazartesi aynı haftada geride kalır.
        var item = Series("2027-03-05 08:00", "2027-03-05 09:00",
            RecurrenceFrequency.Weekly, interval: 2, mask: Mask(1, 5));

        Assert.Equal(
            ["2027-03-05", "2027-03-15", "2027-03-19", "2027-03-29"],
            Days(item, "2027-03-01", "2027-04-01"));
    }

    [Fact]
    public void Ayin_otuz_biri_kisa_aylarda_atlanir()
    {
        var item = Series("2027-01-31 10:00", "2027-01-31 11:00",
            RecurrenceFrequency.Monthly);

        Assert.Equal(
            ["2027-01-31", "2027-03-31", "2027-05-31"],
            Days(item, "2027-01-01", "2027-07-01"));
    }

    [Fact]
    public void Yirmi_dokuz_subat_yalnizca_artik_yillarda_tekrarlanir()
    {
        var item = Series("2028-02-29 00:00", "2028-02-29 23:59",
            RecurrenceFrequency.Yearly);

        Assert.Empty(Days(item, "2029-01-01", "2030-01-01"));
        Assert.Equal(["2032-02-29"], Days(item, "2032-01-01", "2033-01-01"));
    }

    [Fact]
    public void Cikarilan_gun_listede_yer_almaz()
    {
        var item = Series("2027-02-01 09:00", "2027-02-01 10:00",
            RecurrenceFrequency.Daily, until: "2027-02-03");
        item.ExcludedDates = [new DateOnly(2027, 2, 2)];

        Assert.Equal(
            ["2027-02-01", "2027-02-03"],
            Days(item, "2027-02-01", "2027-03-01"));
        Assert.Null(_service.Find(item, new DateOnly(2027, 2, 2)));
        Assert.NotNull(_service.Find(item, new DateOnly(2027, 2, 3)));
    }

    [Fact]
    public void Onceki_gunden_tasan_tekrar_da_bulunur()
    {
        // Cuma 18.00'de başlayıp Pazar 20.00'de biten haftalık etkinlik
        var item = Series("2027-06-04 18:00", "2027-06-06 20:00",
            RecurrenceFrequency.Weekly, mask: Mask(5));

        Assert.Equal(["2027-06-11"], Days(item, "2027-06-13", "2027-06-14"));
    }

    [Fact]
    public void Gece_yarisi_biten_etkinlik_ertesi_gune_tasmaz()
    {
        var item = Series("2027-02-01 23:00", "2027-02-02 00:00",
            RecurrenceFrequency.Daily, until: "2027-02-01");

        Assert.Single(Days(item, "2027-02-01", "2027-02-02"));
        Assert.Empty(Days(item, "2027-02-02", "2027-02-03"));
    }

    [Fact]
    public void Tum_tekrarlari_cikarilan_seri_bos_sayilir()
    {
        var item = Series("2027-02-01 09:00", "2027-02-01 10:00",
            RecurrenceFrequency.Daily, until: "2027-02-02");

        Assert.True(_service.HasAnyOccurrence(item));

        item.ExcludedDates =
            [new DateOnly(2027, 2, 1), new DateOnly(2027, 2, 2)];

        Assert.False(_service.HasAnyOccurrence(item));
    }

    [Theory]
    // Çarşamba serisi bir gün ileri, bir gün geri ve önceki Cuma'ya
    [InlineData(1, 4, "2027-03-04")]
    [InlineData(-1, 2, "2027-03-02")]
    [InlineData(-5, 5, "2027-02-26")]
    public void Haftalik_seri_kaydirilinca_kurala_uyan_ilk_gune_hizalanir(
        int dayDelta,
        int weekday,
        string expected)
    {
        var rule = new RecurrenceRule
        {
            Frequency = RecurrenceFrequency.Weekly,
            WeekdayMask = Mask(weekday)
        };

        Assert.Equal(
            DateOnly.Parse(expected),
            RecurrenceService.ShiftSeriesStart(
                new DateOnly(2027, 3, 3), dayDelta, rule));
    }

    [Fact]
    public void Saatler_turkiye_saatinden_utcye_cevrilir()
    {
        Assert.Equal(
            new DateTime(2027, 1, 1, 6, 0, 0, DateTimeKind.Utc),
            _service.ToUtc(new DateTime(2027, 1, 1, 9, 0, 0)));
    }

    // ---------------------------------------------------------------
    // Arama: serinin en yakın tekrarı

    [Fact]
    public void En_yakin_gelecek_ve_gecmis_tekrar_bulunur()
    {
        var item = Series("2027-01-04 09:00", "2027-01-04 10:00",
            RecurrenceFrequency.Weekly, mask: Mask(1));

        // Pazartesi 09.30: süren tekrar henüz geçmiş sayılmaz.
        var now = _service.ToUtc(new DateTime(2027, 2, 15, 9, 30, 0));

        Assert.Equal(
            new DateOnly(2027, 2, 15),
            _service.FindFirst(item, now, now.AddYears(1))!.Date);
        Assert.Equal(
            new DateOnly(2027, 2, 8),
            _service.FindLast(item, DateTime.UnixEpoch, now, now)!.Date);
    }

    [Fact]
    public void Uzun_sure_once_bitmis_serinin_son_tekrari_bulunur()
    {
        var item = Series("1950-03-01 09:00", "1950-03-01 10:00",
            RecurrenceFrequency.Daily, until: "1960-05-05");
        var now = new DateTime(2027, 1, 1, 0, 0, 0, DateTimeKind.Utc);

        Assert.Equal(
            new DateOnly(1960, 5, 5),
            _service.FindLast(item, DateTime.UnixEpoch.AddYears(-70), now, now)!
                .Date);
        Assert.Null(_service.FindFirst(item, now, now.AddYears(100)));
    }

    [Fact]
    public void Baslamamis_serinin_gecmis_tekrari_yoktur()
    {
        var item = Series("2027-06-01 09:00", "2027-06-01 10:00",
            RecurrenceFrequency.Daily);
        var now = new DateTime(2027, 1, 1, 0, 0, 0, DateTimeKind.Utc);

        Assert.Null(_service.FindLast(item, DateTime.UnixEpoch, now, now));
    }
}
