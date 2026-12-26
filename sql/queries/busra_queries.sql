/* =====================================================================
   queries/busra_queries.sql
   Sorumlu : Büşra
   Önkoşul : 01_core, 05_shop, seed/01, seed/04 ve 06_advanced_busra.sql
   İçerik  : A) nesne denemeleri, B) JOIN / alt sorgu / pencere fonksiyonu,
             C) UPDATE ve DELETE örnekleri (ROLLBACK ile veri değişmez)
   ===================================================================== */
USE pati_db;
GO

/* ============================ A) NESNE DENEMELERİ ============================ */

-- A1. Yakındaki yerler: il merkezine 2 km içindeki bakıcı ve veterinerler
EXEC dbo.sp_find_nearby_places @lat = 38.6748, @lng = 39.2232, @radius_km = 2, @at = '2026-12-21T10:00:00';

-- A2. Yalnızca 'vet' türündeki sağlayıcılar, 10 km içinde ('clinic' ayrı bir türdür)
EXEC dbo.sp_find_nearby_places @lat = 38.6748, @lng = 39.2232, @radius_km = 10, @provider_type = N'vet', @at = '2026-12-21T10:00:00';

-- A3. Sipariş ver: 2 adet yetişkin köpek maması + 1 ödül maması
--     Beklenen toplam: 2 x 389,90 + 89,90 = 869,70. Stoklar: 40 -> 38 ve 80 -> 79
DECLARE @uid INT = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
DECLARE @aid INT = (SELECT id FROM addresses WHERE user_id = @uid AND title = N'Ev');
DECLARE @p1  INT = (SELECT id FROM products WHERE name = N'Yetişkin Köpek Maması 3 kg');
DECLARE @p2  INT = (SELECT id FROM products WHERE name = N'Ödül Maması (Köpek)');
DECLARE @items NVARCHAR(MAX) = CONCAT(N'[{"product_id":', @p1, N',"quantity":2},{"product_id":', @p2, N',"quantity":1}]');
DECLARE @oid INT;

EXEC dbo.sp_place_order @user_id = @uid, @address_id = @aid, @items_json = @items, @order_id = @oid OUTPUT;

SELECT @oid AS new_order_id, dbo.fn_order_total(@oid) AS total;
SELECT id, name, stock FROM products WHERE id IN (@p1, @p2);
GO

-- A4. Hata denemesi: stoktan fazla ürün. Beklenen: hata 50015 (Yetersiz stok), kayıt eklenmez
DECLARE @uid2 INT = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
DECLARE @aid2 INT = (SELECT id FROM addresses WHERE user_id = @uid2 AND title = N'Ev');
DECLARE @p3   INT = (SELECT id FROM products WHERE name = N'Kuş Yemi 500 g');
DECLARE @items2 NVARCHAR(MAX) = CONCAT(N'[{"product_id":', @p3, N',"quantity":999}]');
DECLARE @oid2 INT;
BEGIN TRY
    EXEC dbo.sp_place_order @user_id = @uid2, @address_id = @aid2, @items_json = @items2, @order_id = @oid2 OUTPUT;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error_no, ERROR_MESSAGE() AS error_message;
END CATCH;
GO

-- A5. Hatalı parametreler. Beklenen: 50020 (koordinat), 50022 (yarıçap), 50021 (tür)
DECLARE @h TABLE (test NVARCHAR(30), hata_no INT, mesaj NVARCHAR(200));
BEGIN TRY
    EXEC dbo.sp_find_nearby_places @lat = 120, @lng = 39.2232;
END TRY
BEGIN CATCH
    INSERT INTO @h VALUES (N'geçersiz koordinat', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;
BEGIN TRY
    EXEC dbo.sp_find_nearby_places @lat = 38.6748, @lng = 39.2232, @radius_km = 0;
END TRY
BEGIN CATCH
    INSERT INTO @h VALUES (N'geçersiz yarıçap', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;
BEGIN TRY
    EXEC dbo.sp_find_nearby_places @lat = 38.6748, @lng = 39.2232, @provider_type = N'market';
END TRY
BEGIN CATCH
    INSERT INTO @h VALUES (N'geçersiz tür', ERROR_NUMBER(), ERROR_MESSAGE());
END CATCH;
SELECT test, hata_no, mesaj FROM @h;
GO

-- A6. Elazığ dışı koordinat (İstanbul). Beklenen: hata 547 (ck_addresses_location)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO addresses (user_id, district_id, title, address_line, location)
    SELECT TOP (1) u.id, d.id, N'Test', N'İstanbul koordinatı denemesi',
           geography::Point(41.0082, 28.9784, 4326)
    FROM users u CROSS JOIN districts d;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS hata_no, ERROR_MESSAGE() AS hata_mesaji;
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
END CATCH;
GO

/* ============================ B) SORGULAR ============================ */

-- B1. JOIN (view): bir siparişin ayrıntıları
SELECT * FROM vw_order_details WHERE order_id = 2 ORDER BY product_name;

-- B2. JOIN + GROUP BY: kategori bazında ciro (iptal edilenler hariç)
SELECT c.name AS category, SUM(oi.quantity * oi.unit_price) AS revenue
FROM order_items oi
JOIN orders             o ON o.id = oi.order_id AND o.status <> N'cancelled'
JOIN products           p ON p.id = oi.product_id
JOIN product_categories c ON c.id = p.category_id
GROUP BY c.name
ORDER BY revenue DESC;

-- B3. JOIN: ilçe bazında sipariş sayısı ve toplam tutar (iptal edilenler hariç)
SELECT d.name AS district,
       COUNT(DISTINCT o.id)             AS order_count,
       SUM(oi.quantity * oi.unit_price) AS total
FROM orders o
JOIN addresses   a  ON a.id  = o.address_id
JOIN districts   d  ON d.id  = a.district_id
JOIN order_items oi ON oi.order_id = o.id
WHERE o.status <> N'cancelled'
GROUP BY d.name;

-- B4. İlişkili alt sorgu: kendi kategorisinin ortalama fiyatından pahalı ürünler
SELECT p.name, p.price
FROM products p
WHERE p.is_deleted = 0
  AND p.price > (SELECT AVG(p2.price) FROM products p2
                 WHERE p2.category_id = p.category_id AND p2.is_deleted = 0)
ORDER BY p.price DESC;

-- B5. Pencere fonksiyonu: kategori içinde fiyata göre sıralama
SELECT c.name AS category, p.name AS product, p.price,
       RANK() OVER (PARTITION BY p.category_id ORDER BY p.price DESC) AS price_rank
FROM products p
JOIN product_categories c ON c.id = p.category_id
WHERE p.is_deleted = 0
ORDER BY c.name, price_rank;

/* ============================ C) UPDATE / DELETE ============================
   Her ikisi de transaction içinde denenir ve ROLLBACK ile geri alınır. */

-- C1. UPDATE: stoğu 25'in altındaki ürünlere 20 adet ekle
BEGIN TRANSACTION;
    UPDATE products
    SET stock = stock + 20, updated_at = SYSDATETIME()
    WHERE stock < 25;
    SELECT name, stock FROM products WHERE stock BETWEEN 20 AND 49 ORDER BY stock;
ROLLBACK TRANSACTION;

-- C2. DELETE: iptal edilmiş siparişi sil. Kalemleri ON DELETE CASCADE ile birlikte gider
BEGIN TRANSACTION;
    SELECT COUNT(*) AS items_before FROM order_items;
    DELETE FROM orders WHERE status = N'cancelled';
    SELECT COUNT(*) AS items_after FROM order_items;
ROLLBACK TRANSACTION;
GO

-- C3. Trigger denemesi: siparişi iptal edince stok geri gelir (ROLLBACK ile geri alınır)
--     Sipariş 2: Kedi Kumu x2, Tırmalama Tahtası x1, Yavru Kedi Maması x3.
--     Temiz örnek veride beklenen: 35 -> 37, 30 -> 31, 55 -> 58
BEGIN TRANSACTION;
    SELECT name, stock AS stock_before FROM products
    WHERE name IN (N'Kedi Kumu 10 L', N'Tırmalama Tahtası', N'Yavru Kedi Maması 1,5 kg') ORDER BY name;
    UPDATE orders SET status = N'cancelled', updated_at = SYSDATETIME() WHERE id = 2;
    SELECT name, stock AS stock_after FROM products
    WHERE name IN (N'Kedi Kumu 10 L', N'Tırmalama Tahtası', N'Yavru Kedi Maması 1,5 kg') ORDER BY name;
ROLLBACK TRANSACTION;
GO
