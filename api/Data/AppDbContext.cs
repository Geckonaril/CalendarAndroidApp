
using Microsoft.EntityFrameworkCore;
using Takvim.Api.Models;

namespace Takvim.Api.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options)
        : base(options)
    {
    }

    public DbSet<AppUser> Users => Set<AppUser>();
    public DbSet<Calendar> Calendars => Set<Calendar>();
    public DbSet<CalendarEvent> Events => Set<CalendarEvent>();
    public DbSet<Category> Categories => Set<Category>();
    public DbSet<Reminder> Reminders => Set<Reminder>();
    public DbSet<Announcement> Announcements => Set<Announcement>();

    /// <summary>
    /// PostgreSQL'in translate işlevi: metindeki harfleri karşılıklarıyla
    /// değiştirir. Yalnızca sorgu içinde kullanılabilir.
    /// </summary>
    public static string Translate(string text, string from, string to) =>
        throw new NotSupportedException();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        modelBuilder
            .HasDbFunction(() => Translate(default!, default!, default!))
            .HasName("translate")
            .IsBuiltIn();

        // USERS
        modelBuilder.Entity<AppUser>(entity =>
        {
            entity.HasKey(x => x.Id);

            entity.Property(x => x.Name)
                .HasMaxLength(100)
                .IsRequired();

            entity.Property(x => x.Email)
                .HasMaxLength(254)
                .IsRequired();

            entity.HasIndex(x => x.Email).IsUnique();

            entity.Property(x => x.PasswordHash)
                .IsRequired();

            entity.Property(x => x.Role)
                .HasMaxLength(20)
                .IsRequired();
        });

        // ANNOUNCEMENTS
        modelBuilder.Entity<Announcement>(entity =>
        {
            entity.HasKey(x => x.Id);

            entity.Property(x => x.Title)
                .HasMaxLength(120)
                .IsRequired();

            entity.Property(x => x.Message)
                .HasMaxLength(1000)
                .IsRequired();
        });

        // CALENDARS
        modelBuilder.Entity<Calendar>(entity =>
        {
            entity.HasKey(x => x.Id);

            entity.Property(x => x.Name)
                .HasMaxLength(100)
                .IsRequired();

            entity.Property(x => x.Description)
                .HasMaxLength(500);

            entity.Property(x => x.ColorHex)
                .HasMaxLength(7)
                .IsRequired();

            entity.HasOne(x => x.User)
                .WithMany(x => x.Calendars)
                .HasForeignKey(x => x.UserId)
                .OnDelete(DeleteBehavior.Cascade);

            entity.HasIndex(x => x.UserId);

            // Her kullanıcının en fazla bir varsayılan takvimi olabilir.
            entity.HasIndex(x => x.UserId, "IX_Calendars_UserId_Default")
                .IsUnique()
                .HasFilter("\"IsDefault\"");
        });

        // CATEGORIES
        modelBuilder.Entity<Category>(entity =>
        {
            entity.HasKey(x => x.Id);

            entity.Property(x => x.Name)
                .HasMaxLength(80)
                .IsRequired();

            entity.Property(x => x.ColorHex)
                .HasMaxLength(7)
                .IsRequired();

            entity.Property(x => x.IconKey)
                .HasMaxLength(40)
                .IsRequired();

            // UserId boşsa kategori tüm kullanıcılara açıktır.
            entity.HasOne(x => x.User)
                .WithMany()
                .HasForeignKey(x => x.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        // EVENTS
        modelBuilder.Entity<CalendarEvent>(entity =>
        {
            entity.HasKey(x => x.Id);

            entity.Property(x => x.Title)
                .HasMaxLength(200)
                .IsRequired();

            entity.Property(x => x.Description)
                .HasMaxLength(2000);

            entity.Property(x => x.Location)
                .HasMaxLength(250);

            entity.Property(x => x.ColorHex)
                .HasMaxLength(7);

            // Tekrar kuralı Events tablosunda ayrı sütunlarda tutulur.
            entity.OwnsOne(x => x.Recurrence, rule =>
            {
                rule.Property(x => x.Frequency)
                    .HasColumnName("RecurrenceFrequency")
                    .HasConversion<string>()
                    .HasMaxLength(10);

                rule.Property(x => x.Interval)
                    .HasColumnName("RecurrenceInterval");

                rule.Property(x => x.WeekdayMask)
                    .HasColumnName("RecurrenceWeekdays");

                rule.Property(x => x.Until)
                    .HasColumnName("RecurrenceUntil");
            });

            entity.Property(x => x.ExcludedDates)
                .HasColumnType("date[]")
                .HasDefaultValueSql("'{}'");

            entity.HasOne(x => x.ParentEvent)
                .WithMany()
                .HasForeignKey(x => x.ParentEventId)
                .OnDelete(DeleteBehavior.Cascade);

            entity.HasOne(x => x.Calendar)
                .WithMany(x => x.Events)
                .HasForeignKey(x => x.CalendarId)
                .OnDelete(DeleteBehavior.Cascade);

            entity.HasOne(x => x.Category)
                .WithMany(x => x.Events)
                .HasForeignKey(x => x.CategoryId)
                .OnDelete(DeleteBehavior.SetNull);

            entity.HasIndex(x =>
                new { x.CalendarId, x.StartAtUtc });
        });

        // REMINDERS
        modelBuilder.Entity<Reminder>(entity =>
        {
            entity.HasKey(x => x.Id);

            entity.HasOne(x => x.Event)
                .WithMany(x => x.Reminders)
                .HasForeignKey(x => x.EventId)
                .OnDelete(DeleteBehavior.Cascade);

            // Bir etkinlikte aynı an için iki hatırlatıcı olamaz.
            entity.HasIndex(x => new { x.EventId, x.MinutesBefore })
                .IsUnique();
        });
    }
}
