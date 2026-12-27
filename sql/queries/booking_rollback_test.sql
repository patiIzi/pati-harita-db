/* =====================================================================
   booking_rollback_test.sql
   Sorumlu : İkra
   Amaç    : Transaction ORTASINDA çakışma (50030) oluştuğunda ilk
             rezervasyon kaydının da ROLLBACK ile geri alındığını göstermek.
   ===================================================================== */
USE pati_db;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @uid1 INT = (SELECT id FROM users WHERE email = N'ayse.demir@patiizi.example');
DECLARE @pid1 INT = (SELECT id FROM pets WHERE name = N'Tarçın' AND owner_id = @uid1);
DECLARE @uid2 INT = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
DECLARE @pid2 INT = (SELECT id FROM pets WHERE name = N'Baron' AND owner_id = @uid2);
DECLARE @sid  INT;
DECLARE @price DECIMAL(10,2);
DECLARE @duration INT;
DECLARE @hata_no INT, @hata NVARCHAR(400);

SELECT @sid = s.id, @price = s.price, @duration = s.duration_minutes
FROM services s
JOIN providers pr ON pr.id = s.provider_id
WHERE pr.business_name = N'Zeynep Evcil Hayvan Bakımı'
  AND s.title = N'Köpek Yürüyüşü (1 Saat)';

IF @sid IS NULL OR @pid1 IS NULL OR @pid2 IS NULL
BEGIN
    PRINT N'DUR: örnek veri bulunamadı.';
    RETURN;
END;

DECLARE @t1 DATETIME2(0) = '2026-12-29T10:00:00';
DECLARE @t2 DATETIME2(0) = '2026-12-29T10:30:00';

/* Tablo değişkeni ROLLBACK'ten etkilenmez, ara durumlar burada saklanır */
DECLARE @durum TABLE (asama NVARCHAR(40), rezervasyon INT);

INSERT INTO @durum
SELECT N'1. Transaction öncesi', COUNT(*) FROM bookings;

BEGIN TRY
    BEGIN TRANSACTION;

    /* 1. rezervasyon geçerli: satır sayısı 1 artar */
    INSERT INTO bookings (user_id, pet_id, service_id, start_time, end_time, total_price, status, payment_status)
    VALUES (@uid1, @pid1, @sid, @t1, DATEADD(MINUTE, @duration, @t1), @price, N'pending', N'paid');

    INSERT INTO @durum
    SELECT N'2. Transaction içinde', COUNT(*) FROM bookings;

    /* 2. rezervasyon çakışıyor: trg_booking_overlap 50030 fırlatır */
    INSERT INTO bookings (user_id, pet_id, service_id, start_time, end_time, total_price, status, payment_status)
    VALUES (@uid2, @pid2, @sid, @t2, DATEADD(MINUTE, @duration, @t2), @price, N'pending', N'unpaid');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SET @hata_no = ERROR_NUMBER();
    SET @hata    = ERROR_MESSAGE();
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
END CATCH;

INSERT INTO @durum
SELECT N'3. ROLLBACK sonrası', COUNT(*) FROM bookings;

SELECT @hata_no AS hata_no, @hata AS hata_mesaji;
SELECT asama, rezervasyon FROM @durum ORDER BY asama;
GO