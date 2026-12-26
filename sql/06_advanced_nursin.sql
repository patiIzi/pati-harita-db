-- sql/06_advanced_nursin.sql
-- Pati İzi - Değerlendirme ve Topluluk İleri Düzey SQL Nesneleri (SQL Server / T-SQL)

USE pati_db;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER FUNCTION dbo.fn_avg_rating (@provider_id INT)
RETURNS DECIMAL(3,2)
AS
BEGIN
    DECLARE @avg DECIMAL(3,2);

    SELECT @avg = CAST(AVG(CAST(r.rating AS DECIMAL(5,2))) AS DECIMAL(3,2))
    FROM dbo.reviews AS r
    WHERE r.provider_id = @provider_id
      AND r.is_deleted = 0;

    RETURN ISNULL(@avg, CAST(0.00 AS DECIMAL(3,2)));
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_update_avg_rating
ON dbo.reviews
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH AffectedProviders AS (
        SELECT provider_id FROM inserted WHERE provider_id IS NOT NULL
        UNION
        SELECT provider_id FROM deleted WHERE provider_id IS NOT NULL
    ),
    ReviewCounts AS (
        SELECT
            ap.provider_id,
            COUNT(r.id) AS active_review_count
        FROM AffectedProviders AS ap
        LEFT JOIN dbo.reviews AS r
            ON r.provider_id = ap.provider_id
           AND r.is_deleted = 0
        GROUP BY ap.provider_id
    )
    UPDATE p
    SET
        p.avg_rating   = dbo.fn_avg_rating(p.id),
        p.review_count = rc.active_review_count
    FROM dbo.providers AS p
    INNER JOIN ReviewCounts AS rc ON rc.provider_id = p.id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_add_review
    @booking_id  INT,
    @reviewer_id INT,
    @rating      INT,
    @comment     NVARCHAR(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @booking_exists BIT = 0;
    DECLARE @provider_id INT;
    DECLARE @booking_user_id INT;
    DECLARE @booking_status NVARCHAR(30);

    IF @rating NOT BETWEEN 1 AND 5
    BEGIN
        THROW 50040, N'Puan 1 ile 5 arasında olmalıdır.', 1;
    END;

    SELECT
        @booking_exists  = 1,
        @provider_id     = s.provider_id,
        @booking_user_id = b.user_id,
        @booking_status  = b.status
    FROM dbo.bookings AS b
    INNER JOIN dbo.services AS s ON s.id = b.service_id
    WHERE b.id = @booking_id;

    IF @booking_exists = 0 OR @provider_id IS NULL
    BEGIN
        THROW 50041, N'Geçerli bir randevu (booking) veya hizmet bulunamadı.', 1;
    END;

    IF @booking_user_id <> @reviewer_id
    BEGIN
        THROW 50042, N'Yalnızca kendi randevunuza değerlendirme ekleyebilirsiniz.', 1;
    END;

    IF @booking_status IS NOT NULL AND LOWER(@booking_status) NOT IN (N'completed', N'tamamlandi', N'tamamlandı')
    BEGIN
        THROW 50043, N'Değerlendirme yalnızca tamamlanmış randevular için eklenebilir.', 1;
    END;

    IF EXISTS (SELECT 1 FROM dbo.reviews WHERE booking_id = @booking_id AND is_deleted = 0)
    BEGIN
        THROW 50044, N'Bu randevu için zaten aktif bir değerlendirme bulunuyor.', 1;
    END;

    BEGIN TRAN;

    INSERT INTO dbo.reviews (booking_id, provider_id, reviewer_id, rating, comment, is_deleted)
    VALUES (@booking_id, @provider_id, @reviewer_id, @rating, @comment, 0);

    DECLARE @review_id INT = SCOPE_IDENTITY();

    COMMIT TRAN;

    SELECT
        r.id AS review_id,
        r.booking_id,
        r.provider_id,
        r.reviewer_id,
        r.rating,
        r.comment,
        p.avg_rating AS updated_avg_rating,
        p.review_count AS updated_review_count
    FROM dbo.reviews AS r
    INNER JOIN dbo.providers AS p ON p.id = r.provider_id
    WHERE r.id = @review_id;
END;
GO

CREATE OR ALTER VIEW dbo.vw_top_rated
AS
SELECT
    p.id AS provider_id,
    p.business_name,
    p.avg_rating,
    COUNT(r.id) AS review_count,
    RANK() OVER (ORDER BY p.avg_rating DESC, COUNT(r.id) DESC, p.id ASC) AS rating_rank
FROM dbo.providers AS p
LEFT JOIN dbo.reviews AS r
    ON r.provider_id = p.id
   AND r.is_deleted = 0
WHERE p.is_deleted = 0
GROUP BY
    p.id,
    p.business_name,
    p.avg_rating;
GO
