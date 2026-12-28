using Takvim.Api.Infrastructure;
using Takvim.Api.Services;

namespace Takvim.Api.Tests;

/// <summary>Hatırlatıcı zamanlarının doğrulanması.</summary>
public class ReminderRulesTests
{
    [Fact]
    public void Liste_siralanir_ve_yinelenenler_cikar()
    {
        Assert.Equal(
            [0, 30, 1440],
            ReminderService.Normalize([1440, 30, 0, 30], isAllDay: false));
    }

    [Theory]
    [InlineData(0, false)]
    [InlineData(ReminderService.MaxMinutesBefore, false)]
    [InlineData(-540, true)] // aynı gün 09.00
    [InlineData(ReminderService.MinAllDayMinutes, true)]
    public void Gecerli_zamanlar_kabul_edilir(int minutes, bool isAllDay)
    {
        ReminderService.Validate(minutes, isAllDay);
    }

    [Theory]
    [InlineData(-1, false)]
    [InlineData(ReminderService.MaxMinutesBefore + 1, false)]
    [InlineData(ReminderService.MinAllDayMinutes - 1, true)]
    public void Gecersiz_zamanlar_reddedilir(int minutes, bool isAllDay)
    {
        var error = Assert.Throws<AppException>(
            () => ReminderService.Validate(minutes, isAllDay));

        Assert.Equal(400, error.StatusCode);
    }

    [Fact]
    public void Besten_fazla_hatirlatici_eklenemez()
    {
        Assert.Throws<AppException>(() =>
            ReminderService.Normalize([0, 5, 10, 15, 30, 60], isAllDay: false));
    }
}
