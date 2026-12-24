-- trg_restore_stock_on_cancel testi. Sonunda her sey geri alinir, veri degismez.
USE pati_db;
GO
SET NOCOUNT ON;

IF OBJECT_ID(N'dbo.trg_restore_stock_on_cancel', N'TR') IS NULL
BEGIN
    PRINT 'DUR: trg_restore_stock_on_cancel kurulu degil.';
    RETURN;
END;

IF NOT EXISTS (SELECT 1 FROM orders o JOIN order_items oi ON oi.order_id = o.id
               WHERE o.id = 2 AND o.status <> N'cancelled')
BEGIN
    PRINT 'DUR: 2 numarali siparis yok, kalemsiz ya da zaten iptal.';
    RETURN;
END;

DECLARE @once   TABLE (product_id INT, stock INT, qty INT);
DECLARE @sonuc  TABLE (test VARCHAR(60), sonuc VARCHAR(5));
DECLARE @hata   INT = 0;

INSERT INTO @once
SELECT p.id, p.stock, SUM(oi.quantity)
FROM order_items oi
JOIN products p ON p.id = oi.product_id
WHERE oi.order_id = 2
GROUP BY p.id, p.stock;

BEGIN TRANSACTION;

-- T1: iptal edince stok geri gelir
UPDATE orders SET status = N'cancelled', updated_at = SYSDATETIME() WHERE id = 2;
INSERT INTO @sonuc
SELECT 'T1 iptalde stok geri gelir',
       CASE WHEN EXISTS (SELECT 1 FROM @once b JOIN products p ON p.id = b.product_id
                         WHERE p.stock <> b.stock + b.qty) THEN 'KALDI' ELSE 'GECTI' END;

-- T2: ayni siparisi tekrar iptal etmek stogu ikinci kez artirmaz
UPDATE orders SET status = N'cancelled', updated_at = SYSDATETIME() WHERE id = 2;
INSERT INTO @sonuc
SELECT 'T2 ikinci iptalde stok artmaz',
       CASE WHEN EXISTS (SELECT 1 FROM @once b JOIN products p ON p.id = b.product_id
                         WHERE p.stock <> b.stock + b.qty) THEN 'KALDI' ELSE 'GECTI' END;

-- T3: iptal edilmis siparis yeniden acilamaz (50016)
BEGIN TRY
    UPDATE orders SET status = N'pending', updated_at = SYSDATETIME() WHERE id = 2;
END TRY
BEGIN CATCH
    SET @hata = ERROR_NUMBER();
END CATCH;
INSERT INTO @sonuc
SELECT 'T3 yeniden acma 50016 verir', CASE WHEN @hata = 50016 THEN 'GECTI' ELSE 'KALDI' END;

IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

-- T4: geri alma sonrasi stoklar ilk haline doner
INSERT INTO @sonuc
SELECT 'T4 veri degismeden kalir',
       CASE WHEN EXISTS (SELECT 1 FROM @once b JOIN products p ON p.id = b.product_id
                         WHERE p.stock <> b.stock) THEN 'KALDI' ELSE 'GECTI' END;

SELECT test, sonuc FROM @sonuc;
SELECT @hata AS t3_hata_no;
GO
