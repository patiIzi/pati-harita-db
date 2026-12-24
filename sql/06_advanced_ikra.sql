/* =====================================================================
   06_advanced_ikra.sql
   Sorumlu : İkra
   Önkoşul : 01_core.sql, 02_pets.sql, 03_care_booking.sql ve örnek
             veriler (seed/01 ve seed/02) yüklenmiş olmalı
   Nesneler: fn_next_vaccine_due, vw_pet_health_summary,
             trg_booking_overlap, sp_create_booking
   ===================================================================== */
USE pati_db;
GO

/* ---------- 1. fn_next_vaccine_due: hayvanın bir sonraki aşı tarihini döner ---------- */
CREATE FUNCTION dbo.fn_next_vaccine_due (@pet_id INT)
RETURNS DATETIME2(0)
AS
BEGIN
    RETURN (
        SELECT MIN(next_due_date)
        FROM vaccinations
        WHERE pet_id = @pet_id
          AND next_due_date IS NOT NULL
          AND next_due_date >= CAST(SYSDATETIME() AS DATE)
    );
END;
GO

/* ---------- 2. vw_pet_health_summary: hayvan, sahip, ırk, son aşı ve sağlık özeti ---------- */
CREATE VIEW vw_pet_health_summary
AS
SELECT p.id                                   AS pet_id,
       p.name                                 AS pet_name,
       u.full_name                            AS owner_name,
       sp.name                                AS species_name,
       b.name                                 AS breed_name,
       p.gender,
       p.weight_kg,
       p.is_neutered,
       dbo.fn_next_vaccine_due(p.id)          AS next_vaccine_due,
       (SELECT COUNT(*)
        FROM vaccinations v
        WHERE v.pet_id = p.id)                AS vaccination_count,
       (SELECT COUNT(*)
        FROM health_records hr
        WHERE hr.pet_id = p.id)               AS health_record_count,
       (SELECT MAX(hr.visit_date)
        FROM health_records hr
        WHERE hr.pet_id = p.id)               AS last_visit_date
FROM pets p
JOIN users   u  ON u.id  = p.owner_id
JOIN breeds  b  ON b.id  = p.breed_id
JOIN species sp ON sp.id = b.species_id
WHERE p.is_deleted = 0;
GO

/* ---------- 3. trg_booking_overlap: aynı sağlayıcıya aynı saatte çakışan rezervasyonu engeller ---------- */
CREATE TRIGGER trg_booking_overlap
ON bookings
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN services s_new ON s_new.id = i.service_id
        JOIN services s_old ON s_old.provider_id = s_new.provider_id
        JOIN bookings b     ON b.service_id = s_old.id
                           AND b.id <> i.id
                           AND b.status <> N'cancelled'
                           AND i.status <> N'cancelled'
                           AND i.start_time < b.end_time
                           AND i.end_time   > b.start_time
    )
    BEGIN
        THROW 50030, N'Bu sağlayıcının seçilen saat aralığında zaten başka bir rezervasyonu var.', 1;
    END
END;
GO

/* ---------- 4. sp_create_booking: rezervasyon ve ödeme durumunu tek transaction içinde kaydeder ----------
   Hata kodları:
   50031 kullanıcı yok, 50032 hayvan kullanıcıya ait değil,
   50033 hizmet yok veya pasif, 50034 geçersiz zaman aralığı,
   50035 geçersiz ödeme durumu */
CREATE PROCEDURE dbo.sp_create_booking
    @user_id        INT,
    @pet_id         INT,
    @service_id     INT,
    @start_time     DATETIME2(0),
    @payment_status NVARCHAR(20) = N'unpaid',
    @booking_id     INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM users WHERE id = @user_id AND is_deleted = 0)
            THROW 50031, N'Kullanıcı bulunamadı.', 1;

        IF NOT EXISTS (SELECT 1 FROM pets WHERE id = @pet_id AND owner_id = @user_id AND is_deleted = 0)
            THROW 50032, N'Evcil hayvan bu kullanıcıya ait değil veya bulunamadı.', 1;

        DECLARE @price    DECIMAL(10,2);
        DECLARE @duration INT;

        SELECT @price = price, @duration = duration_minutes
        FROM services
        WHERE id = @service_id AND is_active = 1;

        IF @price IS NULL
            THROW 50033, N'Hizmet bulunamadı veya aktif değil.', 1;

        IF @start_time IS NULL
            THROW 50034, N'Geçerli bir başlangıç zamanı girilmelidir.', 1;

        IF @payment_status NOT IN (N'unpaid', N'paid', N'refunded')
            THROW 50035, N'Geçersiz ödeme durumu.', 1;

        DECLARE @end_time DATETIME2(0) = DATEADD(MINUTE, @duration, @start_time);

        BEGIN TRANSACTION;

            -- Çakışma varsa trg_booking_overlap 50030 hatası fırlatır ve transaction geri alınır
            INSERT INTO bookings (user_id, pet_id, service_id, start_time, end_time, total_price, status, payment_status)
            VALUES (@user_id, @pet_id, @service_id, @start_time, @end_time, @price, N'pending', @payment_status);

            SET @booking_id = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO