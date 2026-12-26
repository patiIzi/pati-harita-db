-- trg_decrease_stock ve trg_restore_stock_on_cancel testi: sipariş ver, iptal et.
-- Sonunda her şey geri alınır, veri değişmez.
USE pati_db;
GO
SET NOCOUNT ON;

IF OBJECT_ID(N'dbo.trg_restore_stock_on_cancel', N'TR') IS NULL
   OR OBJECT_ID(N'dbo.sp_place_order', N'P') IS NULL
BEGIN
    PRINT N'DUR: önce 06_advanced_busra.sql çalıştırılmalı.';
    RETURN;
END;

DECLARE @uid INT = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
DECLARE @aid INT = (SELECT TOP (1) id FROM addresses WHERE user_id = @uid AND title = N'Ev');
DECLARE @p1  INT = (SELECT id FROM products WHERE name = N'Yetişkin Köpek Maması 3 kg');
DECLARE @p2  INT = (SELECT id FROM products WHERE name = N'Ödül Maması (Köpek)');

IF @aid IS NULL OR @p1 IS NULL OR @p2 IS NULL
BEGIN
    PRINT N'DUR: örnek veri bulunamadı.';
    RETURN;
END;

DECLARE @items NVARCHAR(MAX) = CONCAT(N'[{"product_id":', @p1,
        N',"quantity":2},{"product_id":', @p2, N',"quantity":1}]');
DECLARE @oid INT, @hata INT = 0;
-- Tablo değişkenleri ROLLBACK'ten etkilenmez
DECLARE @stok  TABLE (asama NVARCHAR(30), mama INT, odul INT);
DECLARE @sonuc TABLE (test NVARCHAR(60), sonuc NVARCHAR(5));

INSERT INTO @stok SELECT N'1 sipariş öncesi',
    (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p2);

BEGIN TRANSACTION;

EXEC dbo.sp_place_order @user_id = @uid, @address_id = @aid,
     @items_json = @items, @order_id = @oid OUTPUT;
INSERT INTO @stok SELECT N'2 sipariş sonrası',
    (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p2);

UPDATE orders SET status = N'cancelled', updated_at = SYSDATETIME() WHERE id = @oid;
INSERT INTO @stok SELECT N'3 iptal sonrası',
    (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p2);

UPDATE orders SET status = N'cancelled', updated_at = SYSDATETIME() WHERE id = @oid;
INSERT INTO @stok SELECT N'4 ikinci iptal sonrası',
    (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p2);

-- İptal edilmiş sipariş yeniden açılamaz; tetikleyici tüm transaction'ı geri alır
BEGIN TRY
    UPDATE orders SET status = N'pending', updated_at = SYSDATETIME() WHERE id = @oid;
END TRY
BEGIN CATCH
    SET @hata = ERROR_NUMBER();
END CATCH;

IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

INSERT INTO @stok SELECT N'5 geri alma sonrası',
    (SELECT stock FROM products WHERE id = @p1), (SELECT stock FROM products WHERE id = @p2);

INSERT INTO @sonuc
SELECT N'T1 siparişte stok düşer',
       CASE WHEN EXISTS (SELECT 1 FROM @stok a CROSS JOIN @stok b
            WHERE a.asama LIKE N'1%' AND b.asama LIKE N'2%'
              AND b.mama = a.mama - 2 AND b.odul = a.odul - 1) THEN N'GEÇTİ' ELSE N'KALDI' END
UNION ALL
SELECT N'T2 iptalde stok ilk haline döner',
       CASE WHEN EXISTS (SELECT 1 FROM @stok a CROSS JOIN @stok b
            WHERE a.asama LIKE N'1%' AND b.asama LIKE N'3%'
              AND b.mama = a.mama AND b.odul = a.odul) THEN N'GEÇTİ' ELSE N'KALDI' END
UNION ALL
SELECT N'T3 ikinci iptalde stok artmaz',
       CASE WHEN EXISTS (SELECT 1 FROM @stok a CROSS JOIN @stok b
            WHERE a.asama LIKE N'3%' AND b.asama LIKE N'4%'
              AND b.mama = a.mama AND b.odul = a.odul) THEN N'GEÇTİ' ELSE N'KALDI' END
UNION ALL
SELECT N'T4 yeniden açma 50016 verir',
       CASE WHEN @hata = 50016 THEN N'GEÇTİ' ELSE N'KALDI' END
UNION ALL
SELECT N'T5 veri değişmeden kalır',
       CASE WHEN EXISTS (SELECT 1 FROM @stok a CROSS JOIN @stok b
            WHERE a.asama LIKE N'1%' AND b.asama LIKE N'5%'
              AND b.mama = a.mama AND b.odul = a.odul) THEN N'GEÇTİ' ELSE N'KALDI' END;

SELECT test, sonuc FROM @sonuc ORDER BY test;
SELECT asama, mama, odul FROM @stok ORDER BY asama;
SELECT @hata AS t4_hata_no;
GO
