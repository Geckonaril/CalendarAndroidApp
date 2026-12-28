using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Takvim.Api.Data.Migrations
{
    /// <summary>
    /// Hatırlatıcı zamanı sabit bir an yerine etkinliğin başlangıcına
    /// göre tutulur. Var olan kayıtlar yeni biçime çevrilir.
    /// </summary>
    public partial class AddRelativeReminders : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_Reminders_EventId",
                table: "Reminders");

            migrationBuilder.AddColumn<int>(
                name: "MinutesBefore",
                table: "Reminders",
                type: "integer",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<bool>(
                name: "IsEnabled",
                table: "Reminders",
                type: "boolean",
                nullable: false,
                defaultValue: true);

            // Sabit an → başlangıçtan kaç dakika önce (izin verilen aralıkta).
            migrationBuilder.Sql("""
                UPDATE "Reminders" AS r
                SET "MinutesBefore" = LEAST(40320, GREATEST(
                    CASE WHEN e."IsAllDay" THEN -1439 ELSE 0 END,
                    ROUND(EXTRACT(EPOCH FROM
                        (e."StartAtUtc" - r."RemindAtUtc")) / 60)::integer))
                FROM "Events" AS e
                WHERE e."Id" = r."EventId";
                """);

            // Aynı ana düşen kayıtlardan yalnızca ilki kalır.
            migrationBuilder.Sql("""
                DELETE FROM "Reminders" AS r
                USING "Reminders" AS other
                WHERE other."EventId" = r."EventId"
                  AND other."MinutesBefore" = r."MinutesBefore"
                  AND other."Id" < r."Id";
                """);

            migrationBuilder.DropColumn(
                name: "RemindAtUtc",
                table: "Reminders");

            migrationBuilder.DropColumn(
                name: "IsSent",
                table: "Reminders");

            migrationBuilder.CreateIndex(
                name: "IX_Reminders_EventId_MinutesBefore",
                table: "Reminders",
                columns: new[] { "EventId", "MinutesBefore" },
                unique: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_Reminders_EventId_MinutesBefore",
                table: "Reminders");

            migrationBuilder.AddColumn<DateTime>(
                name: "RemindAtUtc",
                table: "Reminders",
                type: "timestamp with time zone",
                nullable: false,
                defaultValue: DateTime.UnixEpoch);

            migrationBuilder.AddColumn<bool>(
                name: "IsSent",
                table: "Reminders",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.Sql("""
                UPDATE "Reminders" AS r
                SET "RemindAtUtc" =
                    e."StartAtUtc" - r."MinutesBefore" * INTERVAL '1 minute'
                FROM "Events" AS e
                WHERE e."Id" = r."EventId";
                """);

            migrationBuilder.DropColumn(
                name: "MinutesBefore",
                table: "Reminders");

            migrationBuilder.DropColumn(
                name: "IsEnabled",
                table: "Reminders");

            migrationBuilder.CreateIndex(
                name: "IX_Reminders_EventId",
                table: "Reminders",
                column: "EventId");
        }
    }
}
