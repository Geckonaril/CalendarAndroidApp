using System;
using System.Collections.Generic;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Takvim.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddCalendarManagement : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "ColorHex",
                table: "Events",
                type: "character varying(7)",
                maxLength: 7,
                nullable: true);

            migrationBuilder.AddColumn<List<DateOnly>>(
                name: "ExcludedDates",
                table: "Events",
                type: "date[]",
                nullable: false,
                defaultValueSql: "'{}'");

            migrationBuilder.AddColumn<int>(
                name: "ParentEventId",
                table: "Events",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "RecurrenceFrequency",
                table: "Events",
                type: "character varying(10)",
                maxLength: 10,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "RecurrenceInterval",
                table: "Events",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<DateOnly>(
                name: "RecurrenceUntil",
                table: "Events",
                type: "date",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "RecurrenceWeekdays",
                table: "Events",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "IconKey",
                table: "Categories",
                type: "character varying(40)",
                maxLength: 40,
                nullable: false,
                defaultValue: "label");

            migrationBuilder.AddColumn<int>(
                name: "UserId",
                table: "Categories",
                type: "integer",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "IsDefault",
                table: "Calendars",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            // Var olan takvimler gizlenmez.
            migrationBuilder.AddColumn<bool>(
                name: "IsVisible",
                table: "Calendars",
                type: "boolean",
                nullable: false,
                defaultValue: true);

            // Her kullanıcının en eski takvimi varsayılan olur.
            migrationBuilder.Sql(
                """
                UPDATE "Calendars" AS c
                SET "IsDefault" = TRUE
                WHERE c."Id" = (
                    SELECT MIN(o."Id")
                    FROM "Calendars" AS o
                    WHERE o."UserId" = c."UserId");
                """);

            // Otomatik yazılmış açıklama artık "Varsayılan" rozetiyle
            // gösteriliyor; aynı bilgi iki kez görünmesin.
            migrationBuilder.Sql(
                """
                UPDATE "Calendars"
                SET "Description" = NULL
                WHERE "IsDefault" AND "Description" = 'Varsayılan takvim';
                """);

            // Tüm kullanıcıların görebileceği hazır kategoriler.
            // Aynı adda ortak kategori varsa yeniden eklenmez.
            migrationBuilder.Sql(
                """
                INSERT INTO "Categories" ("Name", "ColorHex", "IconKey")
                SELECT v.name, v.color, v.icon
                FROM (VALUES
                    (1,  'İş',        '#3B6FD4', 'work'),
                    (2,  'Eğitim',    '#7A5AF0', 'school'),
                    (3,  'Toplantı',  '#2A8FA8', 'groups'),
                    (4,  'Aile',      '#D9713A', 'home'),
                    (5,  'Sosyal',    '#C24F9E', 'celebration'),
                    (6,  'Doğum günü','#D64A72', 'cake'),
                    (7,  'Sağlık',    '#D1493F', 'health'),
                    (8,  'Spor',      '#3E9A54', 'fitness'),
                    (9,  'Seyahat',   '#2F86D1', 'flight'),
                    (10, 'Ödeme',     '#A67C1A', 'payments')
                ) AS v(position, name, color, icon)
                WHERE NOT EXISTS (
                    SELECT 1
                    FROM "Categories" AS c
                    WHERE c."UserId" IS NULL AND c."Name" = v.name)
                ORDER BY v.position;
                """);

            migrationBuilder.CreateIndex(
                name: "IX_Events_ParentEventId",
                table: "Events",
                column: "ParentEventId");

            migrationBuilder.CreateIndex(
                name: "IX_Categories_UserId",
                table: "Categories",
                column: "UserId");

            migrationBuilder.CreateIndex(
                name: "IX_Calendars_UserId_Default",
                table: "Calendars",
                column: "UserId",
                unique: true,
                filter: "\"IsDefault\"");

            migrationBuilder.AddForeignKey(
                name: "FK_Categories_Users_UserId",
                table: "Categories",
                column: "UserId",
                principalTable: "Users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.AddForeignKey(
                name: "FK_Events_Events_ParentEventId",
                table: "Events",
                column: "ParentEventId",
                principalTable: "Events",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            // UserId sütunu kalkınca kişisel kategoriler herkese
            // açılmasın; hazır kategoriler de bu migration'a aittir.
            migrationBuilder.Sql(
                """
                DELETE FROM "Categories"
                WHERE "UserId" IS NOT NULL
                   OR "Name" IN ('İş', 'Eğitim', 'Toplantı', 'Aile', 'Sosyal',
                        'Doğum günü', 'Sağlık', 'Spor', 'Seyahat', 'Ödeme');
                """);

            // Seriler tekrar bilgisi olmadan anlamını yitirir;
            // seriden ayrılmış kayıtlar bağımsız etkinlik olarak kalır.

            migrationBuilder.DropForeignKey(
                name: "FK_Categories_Users_UserId",
                table: "Categories");

            migrationBuilder.DropForeignKey(
                name: "FK_Events_Events_ParentEventId",
                table: "Events");

            migrationBuilder.DropIndex(
                name: "IX_Events_ParentEventId",
                table: "Events");

            migrationBuilder.DropIndex(
                name: "IX_Categories_UserId",
                table: "Categories");

            migrationBuilder.DropIndex(
                name: "IX_Calendars_UserId_Default",
                table: "Calendars");

            migrationBuilder.DropColumn(
                name: "ColorHex",
                table: "Events");

            migrationBuilder.DropColumn(
                name: "ExcludedDates",
                table: "Events");

            migrationBuilder.DropColumn(
                name: "ParentEventId",
                table: "Events");

            migrationBuilder.DropColumn(
                name: "RecurrenceFrequency",
                table: "Events");

            migrationBuilder.DropColumn(
                name: "RecurrenceInterval",
                table: "Events");

            migrationBuilder.DropColumn(
                name: "RecurrenceUntil",
                table: "Events");

            migrationBuilder.DropColumn(
                name: "RecurrenceWeekdays",
                table: "Events");

            migrationBuilder.DropColumn(
                name: "IconKey",
                table: "Categories");

            migrationBuilder.DropColumn(
                name: "UserId",
                table: "Categories");

            migrationBuilder.DropColumn(
                name: "IsDefault",
                table: "Calendars");

            migrationBuilder.DropColumn(
                name: "IsVisible",
                table: "Calendars");
        }
    }
}
