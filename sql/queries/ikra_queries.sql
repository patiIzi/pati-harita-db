/* =====================================================================
   queries/ikra_queries.sql
   Sorumlu : İkra
   Önkoşul : 01_core, 02_pets, 03_care_booking, seed/01, seed/02 ve
             06_advanced_ikra.sql çalıştırılmış olmalı
   İçerik  : A) nesne denemeleri, B) JOIN / alt sorgu / pencere fonksiyonu,
             C) UPDATE ve DELETE örnekleri (ROLLBACK ile veri değişmez)
   ===================================================================== */
USE pati_db;
GO

/* ============================ A) NESNE DENEMELERİ ============================ */

-- A1. View denemesi: tüm hayvanların sağlık ve sonraki aşı özeti
SELECT * FROM vw_pet_health_summary ORDER BY owner_name, pet_name;

-- A2. Function denemesi: Tarçın'ın bir sonraki aşı tarihi
DECLARE @tarcin_id INT = (SELECT id FROM pets WHERE name = N'Tarçın');
SELECT N'Tarçın' AS pet_name, dbo.fn_next_vaccine_due(@tarcin_id) AS next_vaccine_due;
GO

-- A3. Stored Procedure denemesi: yeni rezervasyon oluştur (başarılı senaryo)
DECLARE @uid INT = (SELECT id FROM users WHERE email = N'ayse.demir@patiizi.example');
DECLARE @pid INT = (SELECT id FROM pets WHERE name = N'Tarçın' AND owner_id = @uid);
DECLARE @sid INT = (SELECT s.id
                    FROM services s
                    JOIN providers pr ON pr.id = s.provider_id
                    WHERE pr.business_name = N'Zeynep Evcil Hayvan Bakımı'
                      AND s.title = N'Köpek Yürüyüşü (1 Saat)');
DECLARE @new_bid INT;

EXEC dbo.sp_create_booking
    @user_id        = @uid,
    @pet_id         = @pid,
    @service_id     = @sid,
    @start_time     = '2026-12-22T10:00:00',
    @payment_status = N'paid',
    @booking_id     = @new_bid OUTPUT;

SELECT @new_bid AS new_booking_id;
SELECT * FROM bookings WHERE id = @new_bid;
GO

-- A4. Trigger hata denemesi: aynı sağlayıcıya çakışan saatte rezervasyon
--     Beklenen: hata 50030 (trg_booking_overlap), kayıt eklenmez
DECLARE @uid2 INT = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
DECLARE @pid2 INT = (SELECT id FROM pets WHERE name = N'Baron' AND owner_id = @uid2);
DECLARE @sid2 INT = (SELECT s.id
                     FROM services s
                     JOIN providers pr ON pr.id = s.provider_id
                     WHERE pr.business_name = N'Zeynep Evcil Hayvan Bakımı'
                       AND s.title = N'Köpek Yürüyüşü (1 Saat)');
DECLARE @bid2 INT;

BEGIN TRY
    EXEC dbo.sp_create_booking
        @user_id        = @uid2,
        @pet_id         = @pid2,
        @service_id     = @sid2,
        @start_time     = '2026-12-22T10:30:00', -- A3 ile çakışır
        @payment_status = N'unpaid',
        @booking_id     = @bid2 OUTPUT;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error_no, ERROR_MESSAGE() AS error_message;
END CATCH;
GO

/* ============================ B) SORGULAR ============================ */

-- B1. JOIN: rezervasyon ayrıntıları (müşteri, hayvan, sağlayıcı, hizmet, ilçe)
SELECT b.id AS booking_id,
       u.full_name AS owner_name,
       p.name AS pet_name,
       pr.business_name,
       d.name AS provider_district,
       s.title AS service_title,
       b.start_time,
       b.end_time,
       b.total_price,
       b.status
FROM bookings b
JOIN users     u  ON u.id  = b.user_id
JOIN pets      p  ON p.id  = b.pet_id
JOIN services  s  ON s.id  = b.service_id
JOIN providers pr ON pr.id = s.provider_id
JOIN addresses a  ON a.id  = pr.address_id
JOIN districts d  ON d.id  = a.district_id
ORDER BY b.start_time DESC;

-- B2. JOIN + GROUP BY: sağlayıcı tipine göre toplam rezervasyon geliri (iptaller hariç)
SELECT pr.provider_type,
       COUNT(b.id)        AS booking_count,
       SUM(b.total_price) AS total_revenue
FROM bookings b
JOIN services  s  ON s.id  = b.service_id
JOIN providers pr ON pr.id = s.provider_id
WHERE b.status <> N'cancelled'
GROUP BY pr.provider_type
ORDER BY total_revenue DESC;

-- B3. Alt sorgu (subquery): kendi türünün ortalama kilosundan ağır hayvanlar
SELECT p.name AS pet_name,
       sp.name AS species_name,
       p.weight_kg
FROM pets p
JOIN breeds  b  ON b.id  = p.breed_id
JOIN species sp ON sp.id = b.species_id
WHERE p.weight_kg > (
    SELECT AVG(p2.weight_kg)
    FROM pets p2
    JOIN breeds b2 ON b2.id = p2.breed_id
    WHERE b2.species_id = b.species_id
)
ORDER BY sp.name, p.weight_kg DESC;

-- B4. Pencere fonksiyonu: her sağlayıcı tipi içinde hizmetleri fiyata göre sıralama
SELECT pr.provider_type,
       pr.business_name,
       s.title,
       s.price,
       RANK() OVER (PARTITION BY pr.provider_type ORDER BY s.price DESC) AS price_rank
FROM services s
JOIN providers pr ON pr.id = s.provider_id
WHERE s.is_active = 1
ORDER BY pr.provider_type, price_rank;

/* ============================ C) UPDATE / DELETE ============================
   Her ikisi de transaction içinde denenir ve ROLLBACK ile geri alınır. */

-- C1. UPDATE: 200 TL altındaki hizmetlere %10 zam yap
BEGIN TRANSACTION;
    SELECT title, price AS old_price FROM services WHERE price < 200.00 ORDER BY price;
    UPDATE services
    SET price = ROUND(price * 1.10, 2)
    WHERE price < 200.00;
    SELECT title, price AS new_price FROM services WHERE price < 220.00 ORDER BY price;
ROLLBACK TRANSACTION;

-- C2. DELETE: iptal edilmiş rezervasyonu sil
BEGIN TRANSACTION;
    SELECT COUNT(*) AS bookings_before FROM bookings;
    DELETE FROM bookings WHERE status = N'cancelled';
    SELECT COUNT(*) AS bookings_after FROM bookings;
ROLLBACK TRANSACTION;
GO