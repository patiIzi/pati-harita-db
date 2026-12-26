/* =====================================================================
   06_advanced_busra.sql
   Sorumlu : Büşra
   Önkoşul : 01_core.sql, 05_shop.sql ve örnek veriler yüklenmiş olmalı
   Nesneler: ix_addresses_location (spatial index), fn_order_total,
             vw_order_details, trg_decrease_stock, trg_restore_stock_on_cancel,
             sp_place_order,
             sp_find_nearby_places, trg_address_owner_fixed
   Not     : Çalıştırırken sqlcmd'ye -I verilmeli (spatial index için
             QUOTED_IDENTIFIER ON gerekir). SSMS'te zaten açıktır.
   ===================================================================== */
USE pati_db;
GO

/* ---------- Spatial index (konum aramalarını hızlandırır) ---------- */
CREATE SPATIAL INDEX ix_addresses_location
    ON addresses (location)
    USING GEOGRAPHY_AUTO_GRID;
GO

/* ---------- fn_order_total: siparişin toplamını kalemlerden hesaplar ---------- */
CREATE FUNCTION dbo.fn_order_total (@order_id INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
    RETURN (SELECT ISNULL(SUM(quantity * unit_price), 0)
            FROM order_items
            WHERE order_id = @order_id);
END;
GO

/* ---------- vw_order_details: sipariş, müşteri, ürün bilgisi bir arada ---------- */
CREATE VIEW vw_order_details
AS
SELECT o.id                         AS order_id,
       o.order_date,
       o.status,
       o.payment_status,
       u.full_name                  AS customer,
       d.name                       AS district,
       c.name                       AS category_name,
       p.name                       AS product_name,
       oi.quantity,
       oi.unit_price,
       oi.quantity * oi.unit_price  AS line_total,
       dbo.fn_order_total(o.id)     AS order_total
FROM orders o
JOIN addresses          a  ON a.id  = o.address_id
JOIN users              u  ON u.id  = a.user_id
JOIN districts          d  ON d.id  = a.district_id
JOIN order_items        oi ON oi.order_id = o.id
JOIN products           p  ON p.id  = oi.product_id
JOIN product_categories c  ON c.id  = p.category_id;
GO

/* ---------- trg_decrease_stock: sipariş kalemi eklenince stok düşer ----------
   Stok yetmezse products.stock üzerindeki CHECK (stock >= 0) hata verir ve
   işlem geri alınır. Kullanıcıya anlaşılır mesaj sp_place_order içinde verilir. */
CREATE TRIGGER trg_decrease_stock
ON order_items
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE p
    SET    p.stock      = p.stock - i.qty,
           p.updated_at = SYSDATETIME()
    FROM products p
    JOIN (SELECT product_id, SUM(quantity) AS qty
          FROM inserted
          GROUP BY product_id) i ON i.product_id = p.id;
END;
GO

/* ---------- trg_restore_stock_on_cancel: sipariş iptal edilince stok geri gelir ----------
   orders.status 'cancelled' olduğunda siparişin kalemlerindeki miktarlar stoğa eklenir.
   İptal edilmiş sipariş tekrar açılamaz (50016), aksi halde stok tutarsız kalırdı. */
CREATE TRIGGER trg_restore_stock_on_cancel
ON orders
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(status)
        RETURN;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN deleted  d ON d.id = i.id
               WHERE d.status = N'cancelled' AND i.status <> N'cancelled')
    BEGIN
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW 50016, N'İptal edilmiş sipariş yeniden açılamaz.', 1;
    END;

    UPDATE p
    SET    p.stock      = p.stock + x.qty,
           p.updated_at = SYSDATETIME()
    FROM products p
    JOIN (SELECT oi.product_id, SUM(oi.quantity) AS qty
          FROM order_items oi
          JOIN inserted i ON i.id = oi.order_id
          JOIN deleted  d ON d.id = i.id
          WHERE i.status = N'cancelled' AND d.status <> N'cancelled'
          GROUP BY oi.product_id) x ON x.product_id = p.id;
END;
GO

/* ---------- sp_place_order: sipariş + kalemler + stok düşümü tek transaction ----------
   @items_json örneği: [{"product_id":1,"quantity":2},{"product_id":3,"quantity":1}]
   Hata kodları: 50010 kullanıcı yok, 50011 adres kullanıcıya ait değil,
   50012 boş veya geçersiz sipariş, 50013 geçersiz miktar, 50014 ürün yok, 50015 yetersiz stok */
CREATE PROCEDURE dbo.sp_place_order
    @user_id    INT,
    @address_id INT,
    @items_json NVARCHAR(MAX),
    @order_id   INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF NOT EXISTS (SELECT 1 FROM users WHERE id = @user_id AND is_deleted = 0)
            THROW 50010, N'Kullanıcı bulunamadı.', 1;

        IF NOT EXISTS (SELECT 1 FROM addresses
                       WHERE id = @address_id AND user_id = @user_id AND is_deleted = 0)
            THROW 50011, N'Adres bu kullanıcıya ait değil.', 1;

        IF @items_json IS NULL
           OR ISJSON(@items_json) <> 1
           OR LEFT(LTRIM(REPLACE(REPLACE(REPLACE(@items_json, CHAR(9), N' '), CHAR(10), N' '), CHAR(13), N' ')), 1) <> N'['
            THROW 50012, N'Sipariş kalemleri geçerli bir JSON dizisi olmalı.', 1;

        DECLARE @raw_items TABLE (product_id INT NULL, quantity INT NULL);

        INSERT INTO @raw_items (product_id, quantity)
        SELECT product_id, quantity
        FROM OPENJSON(@items_json)
             WITH (product_id INT '$.product_id', quantity INT '$.quantity');

        IF NOT EXISTS (SELECT 1 FROM @raw_items)
            THROW 50012, N'Sipariş boş olamaz.', 1;

        IF EXISTS (SELECT 1 FROM @raw_items WHERE product_id IS NULL)
            THROW 50014, N'Ürün bulunamadı.', 1;

        IF EXISTS (SELECT 1 FROM @raw_items WHERE quantity IS NULL OR quantity <= 0)
            THROW 50013, N'Miktar sıfırdan büyük olmalı.', 1;

        DECLARE @items TABLE (product_id INT NOT NULL, quantity INT NOT NULL);

        INSERT INTO @items (product_id, quantity)
        SELECT product_id, SUM(quantity)
        FROM @raw_items
        GROUP BY product_id;

        IF EXISTS (SELECT 1
                   FROM @items i
                   LEFT JOIN products p ON p.id = i.product_id AND p.is_deleted = 0
                   WHERE p.id IS NULL)
            THROW 50014, N'Ürün bulunamadı.', 1;

        BEGIN TRANSACTION;

            -- Stok, transaction içinde kilitli okunur: aynı ürünü isteyen ikinci
            -- sipariş bu işlem bitene kadar bekler ve güncel stoğu görür.
            IF EXISTS (SELECT 1
                       FROM @items i
                       JOIN products p WITH (UPDLOCK, HOLDLOCK) ON p.id = i.product_id
                       WHERE p.stock < i.quantity)
                THROW 50015, N'Yetersiz stok.', 1;

            INSERT INTO orders (address_id)
            VALUES (@address_id);

            SET @order_id = SCOPE_IDENTITY();

            -- Kalem eklenince trg_decrease_stock stokları düşer
            INSERT INTO order_items (order_id, product_id, quantity, unit_price)
            SELECT @order_id, i.product_id, i.quantity, p.price
            FROM @items i
            JOIN products p ON p.id = i.product_id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* ---------- sp_find_nearby_places: seçilen noktanın yakınındaki müsait bakıcı ve veterinerler ----------
   providers + addresses üzerinden çalışır. @at (boşsa şu an) zamanında availability kaydı olanlar gelir.
   Gün numarası: 1 = Pazartesi ... 7 = Pazar. @only_available = 0 ise müsaitlik filtresi kapanır. */
CREATE OR ALTER PROCEDURE dbo.sp_find_nearby_places
    @lat            FLOAT,
    @lng            FLOAT,
    @radius_km      FLOAT        = 5,
    @provider_type  NVARCHAR(20) = NULL,   -- 'sitter', 'vet', 'clinic' ya da NULL (hepsi)
    @at             DATETIME2(0) = NULL,   -- NULL ise şu an
    @only_available BIT          = 1       -- 1: o anda müsait olanlar, 0: hepsi
AS
BEGIN
    SET NOCOUNT ON;

    IF @lat IS NULL OR @lng IS NULL OR @lat NOT BETWEEN -90 AND 90 OR @lng NOT BETWEEN -180 AND 180
        THROW 50020, N'Geçersiz koordinat.', 1;

    IF @radius_km IS NULL OR @radius_km <= 0
        THROW 50022, N'Yarıçap sıfırdan büyük olmalı.', 1;

    IF @provider_type IS NOT NULL AND @provider_type NOT IN (N'sitter', N'vet', N'clinic')
        THROW 50021, N'Geçersiz sağlayıcı türü.', 1;

    DECLARE @here GEOGRAPHY = geography::Point(@lat, @lng, 4326);
    DECLARE @when DATETIME2(0) = COALESCE(@at, SYSDATETIME());
    -- 1900-01-01 Pazartesi idi: 1 = Pazartesi ... 7 = Pazar (DATEFIRST'ten bağımsız)
    DECLARE @dow  TINYINT   = (DATEDIFF(DAY, '19000101', CAST(@when AS DATE)) % 7) + 1;
    DECLARE @time TIME      = CAST(@when AS TIME);

    SELECT p.id            AS provider_id,
           p.business_name,
           p.provider_type,
           u.full_name,
           d.name          AS district,
           a.address_line,
           p.avg_rating,
           p.review_count,
           a.location.Lat  AS latitude,
           a.location.Long AS longitude,
           CAST(a.location.STDistance(@here) / 1000.0 AS DECIMAL(6,2)) AS distance_km,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM availability av
                                  WHERE av.provider_id = p.id AND av.is_available = 1
                                    AND av.day_of_week = @dow
                                    AND @time >= av.start_time AND @time < av.end_time)
                     THEN 1 ELSE 0 END AS BIT) AS is_available
    FROM providers p
    JOIN users     u ON u.id = p.user_id    AND u.is_deleted = 0
    JOIN addresses a ON a.id = p.address_id AND a.is_deleted = 0
    JOIN districts d ON d.id = a.district_id
    WHERE p.is_deleted = 0
      AND a.location IS NOT NULL
      AND (@provider_type IS NULL OR p.provider_type = @provider_type)
      AND a.location.STDistance(@here) <= @radius_km * 1000
      AND (@only_available = 0
           OR EXISTS (SELECT 1 FROM availability av
                      WHERE av.provider_id = p.id AND av.is_available = 1
                        AND av.day_of_week = @dow
                        AND @time >= av.start_time AND @time < av.end_time))
    ORDER BY a.location.STDistance(@here);
END;
GO

/* ---------- trg_address_owner_fixed: adresin sahibi değiştirilemez ----------
   Siparişin müşterisi addresses.user_id üzerinden bulunur (orders'ta user_id yok).
   Sahip değişseydi eski siparişler başka müşteriye geçerdi (50017). */
CREATE TRIGGER trg_address_owner_fixed
ON addresses
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN deleted  d ON d.id = i.id
               WHERE i.user_id <> d.user_id)
    BEGIN
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW 50017, N'Adresin sahibi değiştirilemez.', 1;
    END;
END;
GO
