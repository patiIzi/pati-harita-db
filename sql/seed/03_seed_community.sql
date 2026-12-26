-- sql/seed/03_seed_community.sql
-- Pati İzi - Topluluk, Etkinlik ve Değerlendirme Seed Verileri (SQL Server / T-SQL)

USE pati_db;
GO

SET NOCOUNT ON;
GO

DECLARE @u1 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 ORDER BY id ASC);
DECLARE @u2 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u1, 0) ORDER BY id ASC);
DECLARE @u3 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u2, 0) ORDER BY id ASC);
SET @u2 = ISNULL(@u2, @u1);
SET @u3 = ISNULL(@u3, @u1);

IF @u1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.posts WHERE title = N'Fırat Kampüs Çevresi Kayıp Tekir Kedi')
BEGIN
    INSERT INTO dbo.posts (user_id, title, body, post_type, is_deleted)
    VALUES
        (@u1, N'Fırat Kampüs Çevresi Kayıp Tekir Kedi',
         N'Dün akşam saatlerinde yeşil tasmalı, sağ kulağı hafif çentikli tekir kedimiz görüldü.',
         N'lost_pet', 0),
        (@u2, N'Kış Aylarında Sokak Canları İçin Mama Noktası',
         N'Rüzgar almayan noktalara kuru mama ve ılık su kabı bırakırken dikkat edilmesi gerekenler.',
         N'tip', 0),
        (@u3, N'Yuvaya Muhtaç 4 Aylık Kırma Köpek',
         N'Aşıları başlanmış, insan canlısı erkek yavru için güvenilir yuva arıyoruz.',
         N'adoption', 0);
END;
GO

DECLARE @u1 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 ORDER BY id ASC);
DECLARE @u2 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u1, 0) ORDER BY id ASC);
DECLARE @u3 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u2, 0) ORDER BY id ASC);
SET @u2 = ISNULL(@u2, @u1);
SET @u3 = ISNULL(@u3, @u1);

DECLARE @p1 INT = (SELECT TOP (1) id FROM dbo.posts WHERE title = N'Fırat Kampüs Çevresi Kayıp Tekir Kedi');
DECLARE @p2 INT = (SELECT TOP (1) id FROM dbo.posts WHERE title = N'Kış Aylarında Sokak Canları İçin Mama Noktası');

IF @p1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.comments WHERE post_id = @p1 AND body = N'Bugün öğleden sonra park girişinde benzer bir kedi gördüm.')
BEGIN
    INSERT INTO dbo.comments (post_id, user_id, parent_comment_id, body, is_deleted)
    VALUES (@p1, @u2, NULL, N'Bugün öğleden sonra park girişinde benzer bir kedi gördüm.', 0);

    DECLARE @c1 INT = SCOPE_IDENTITY();

    INSERT INTO dbo.comments (post_id, user_id, parent_comment_id, body, is_deleted)
    VALUES (@p1, @u1, @c1, N'Teşekkürler, tasma rengi de aynı mıydı acaba?', 0);
END;

IF @p2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.comments WHERE post_id = @p2 AND body = N'Metal kaplar yerine seramik veya plastik daha az donuyor.')
BEGIN
    INSERT INTO dbo.comments (post_id, user_id, parent_comment_id, body, is_deleted)
    VALUES (@p2, @u3, NULL, N'Metal kaplar yerine seramik veya plastik daha az donuyor.', 0);
END;
GO

DECLARE @u1 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 ORDER BY id ASC);
DECLARE @u2 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u1, 0) ORDER BY id ASC);
SET @u2 = ISNULL(@u2, @u1);

DECLARE @p1 INT = (SELECT TOP (1) id FROM dbo.posts WHERE title = N'Fırat Kampüs Çevresi Kayıp Tekir Kedi');
DECLARE @p2 INT = (SELECT TOP (1) id FROM dbo.posts WHERE title = N'Kış Aylarında Sokak Canları İçin Mama Noktası');
DECLARE @c1 INT = (SELECT TOP (1) id FROM dbo.comments WHERE post_id = @p1 ORDER BY id ASC);

IF @p1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.likes WHERE user_id = @u2 AND post_id = @p1)
    INSERT INTO dbo.likes (user_id, post_id, comment_id) VALUES (@u2, @p1, NULL);

IF @p2 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.likes WHERE user_id = @u1 AND post_id = @p2)
    INSERT INTO dbo.likes (user_id, post_id, comment_id) VALUES (@u1, @p2, NULL);

IF @c1 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.likes WHERE user_id = @u1 AND comment_id = @c1)
    INSERT INTO dbo.likes (user_id, post_id, comment_id) VALUES (@u1, NULL, @c1);
GO

DECLARE @u1 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 ORDER BY id ASC);
DECLARE @u2 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u1, 0) ORDER BY id ASC);
SET @u2 = ISNULL(@u2, @u1);

IF NOT EXISTS (SELECT 1 FROM dbo.events WHERE title = N'Hafta Sonu Pati Yürüyüşü')
BEGIN
    INSERT INTO dbo.events (organizer_id, title, description, location_text, event_start, event_end, status, is_deleted)
    VALUES
        (@u1, N'Hafta Sonu Pati Yürüyüşü',
         N'Sahil yürüyüş yolunda sosyal mesafeli ve tasmalı köpek buluşması.',
         N'Elazığ Kültür Park Girişi',
         DATEADD(DAY, 7, SYSUTCDATETIME()),
         DATEADD(HOUR, 2, DATEADD(DAY, 7, SYSUTCDATETIME())),
         N'upcoming', 0),
        (@u2, N'Mama Kumbarası Hazırlık Atölyesi',
         N'Gönüllülerle kışlık besleme noktaları için paketleme etkinliği.',
         N'Merkez Gönüllü Evi',
         DATEADD(DAY, 14, SYSUTCDATETIME()),
         NULL,
         N'upcoming', 0);
END;
GO

DECLARE @u1 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 ORDER BY id ASC);
DECLARE @u2 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u1, 0) ORDER BY id ASC);
DECLARE @u3 INT = (SELECT TOP (1) id FROM dbo.users WHERE is_deleted = 0 AND id > ISNULL(@u2, 0) ORDER BY id ASC);
SET @u2 = ISNULL(@u2, @u1);
SET @u3 = ISNULL(@u3, @u1);

DECLARE @e1 INT = (SELECT TOP (1) id FROM dbo.events WHERE title = N'Hafta Sonu Pati Yürüyüşü');
DECLARE @e2 INT = (SELECT TOP (1) id FROM dbo.events WHERE title = N'Mama Kumbarası Hazırlık Atölyesi');

IF @e1 IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.event_participants WHERE event_id = @e1 AND user_id = @u1)
        INSERT INTO dbo.event_participants (event_id, user_id, status) VALUES (@e1, @u1, N'going');
    IF NOT EXISTS (SELECT 1 FROM dbo.event_participants WHERE event_id = @e1 AND user_id = @u2)
        INSERT INTO dbo.event_participants (event_id, user_id, status) VALUES (@e1, @u2, N'interested');
END;

IF @e2 IS NOT NULL
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.event_participants WHERE event_id = @e2 AND user_id = @u3)
        INSERT INTO dbo.event_participants (event_id, user_id, status) VALUES (@e2, @u3, N'going');
END;
GO

;WITH CandidateBookings AS (
    SELECT TOP (2)
        b.id AS booking_id,
        s.provider_id,
        b.user_id AS reviewer_id
    FROM dbo.bookings AS b
    INNER JOIN dbo.services AS s ON s.id = b.service_id
    INNER JOIN dbo.providers AS pr ON pr.id = s.provider_id
    WHERE NOT EXISTS (SELECT 1 FROM dbo.reviews AS r WHERE r.booking_id = b.id)
    ORDER BY b.id ASC
)
INSERT INTO dbo.reviews (booking_id, provider_id, reviewer_id, rating, comment, is_deleted)
SELECT
    cb.booking_id,
    cb.provider_id,
    cb.reviewer_id,
    CASE WHEN ROW_NUMBER() OVER (ORDER BY cb.booking_id) = 1 THEN 5 ELSE 4 END,
    N'Zamanında ve ilgili hizmet için teşekkürler.',
    0
FROM CandidateBookings AS cb;
GO

-- Seed sonrası providers puan ve yorum sayısı güncellemesi
UPDATE p
SET
    p.avg_rating = ISNULL(stats.avg_rating, CAST(0.00 AS DECIMAL(3,2))),
    p.review_count = ISNULL(stats.review_count, 0)
FROM dbo.providers AS p
LEFT JOIN (
    SELECT
        r.provider_id,
        CAST(AVG(CAST(r.rating AS DECIMAL(5,2))) AS DECIMAL(3,2)) AS avg_rating,
        COUNT(r.id) AS review_count
    FROM dbo.reviews AS r
    WHERE r.is_deleted = 0
    GROUP BY r.provider_id
) AS stats ON stats.provider_id = p.id;
GO
