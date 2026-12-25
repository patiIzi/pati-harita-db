/* =====================================================================
   rollback_test.sql
   Sorumlu : Büşra
   Amaç    : Transaction ORTASINDA hata oluşunca önceki değişikliklerin
             (sipariş, kalem, stok) ROLLBACK ile geri alındığını göstermek.
   ===================================================================== */
USE pati_db;
GO
SET NOCOUNT ON;

DECLARE @uid INT = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
DECLARE @aid INT = (SELECT id FROM addresses WHERE user_id = @uid AND title = N'Ev');
DECLARE @p1  INT = (SELECT id FROM products WHERE name = N'Yetişkin Köpek Maması 3 kg');
DECLARE @p3  INT = (SELECT id FROM products WHERE name = N'Kuş Yemi 500 g');
DECLARE @oid INT, @hata_no INT, @hata NVARCHAR(400);

IF @aid IS NULL OR @p1 IS NULL OR @p3 IS NULL
BEGIN
    PRINT N'DUR: örnek veri bulunamadı.';
    RETURN;
END;

/* Tablo değişkeni ROLLBACK'ten etkilenmez, ara durumlar burada saklanır */
DECLARE @durum TABLE (asama NVARCHAR(40), siparis INT, kalem INT, stok_mama INT, stok_yem INT);

INSERT INTO @durum
SELECT N'1. Transaction öncesi',
       (SELECT COUNT(*) FROM orders), (SELECT COUNT(*) FROM order_items),
       (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p3);

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO orders (user_id, address_id) VALUES (@uid, @aid);
    SET @oid = SCOPE_IDENTITY();

    /* 1. kalem geçerli: trigger stoğu 1 düşürür */
    INSERT INTO order_items (order_id, product_id, quantity, unit_price)
    SELECT @oid, id, 1, price FROM products WHERE id = @p1;

    INSERT INTO @durum
    SELECT N'2. Transaction içinde',
           (SELECT COUNT(*) FROM orders), (SELECT COUNT(*) FROM order_items),
           (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p3);

    /* 2. kalem hatalı: stok yetmez, ck_products_stock ihlal edilir */
    INSERT INTO order_items (order_id, product_id, quantity, unit_price)
    SELECT @oid, id, 999, price FROM products WHERE id = @p3;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SET @hata_no = ERROR_NUMBER();
    SET @hata = ERROR_MESSAGE();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
END CATCH;

INSERT INTO @durum
SELECT N'3. ROLLBACK sonrası',
       (SELECT COUNT(*) FROM orders), (SELECT COUNT(*) FROM order_items),
       (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p3);

SELECT @hata_no AS hata_no, @hata AS hata_mesaji;
SELECT asama, siparis, kalem, stok_mama, stok_yem FROM @durum ORDER BY asama;
GO
