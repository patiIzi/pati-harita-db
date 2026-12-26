-- sql/queries/nursin_queries.sql
-- Pati İzi - Topluluk, Etkinlik ve Değerlendirme Sorguları (SQL Server / T-SQL)

USE pati_db;
GO

SELECT
    p.id AS post_id,
    p.post_type,
    p.title,
    u.full_name AS author_name,
    COUNT(DISTINCT CASE WHEN c.is_deleted = 0 THEN c.id END) AS comment_count,
    COUNT(DISTINCT l.id) AS like_count,
    p.created_at
FROM dbo.posts AS p
INNER JOIN dbo.users AS u ON u.id = p.user_id
LEFT JOIN dbo.comments AS c ON c.post_id = p.id
LEFT JOIN dbo.likes AS l ON l.post_id = p.id
WHERE p.is_deleted = 0
GROUP BY p.id, p.post_type, p.title, u.full_name, p.created_at
ORDER BY p.created_at DESC;
GO

SELECT
    c.post_id,
    c.id AS comment_id,
    c.parent_comment_id,
    u.full_name AS commenter_name,
    c.body,
    COUNT(l.id) AS comment_like_count,
    c.created_at
FROM dbo.comments AS c
INNER JOIN dbo.users AS u ON u.id = c.user_id
LEFT JOIN dbo.likes AS l ON l.comment_id = c.id
WHERE c.is_deleted = 0
GROUP BY c.post_id, c.id, c.parent_comment_id, u.full_name, c.body, c.created_at
ORDER BY c.post_id ASC, ISNULL(c.parent_comment_id, c.id) ASC, c.created_at ASC;
GO

SELECT
    e.id AS event_id,
    e.title,
    e.location_text,
    e.event_start,
    e.event_end,
    e.status,
    SUM(CASE WHEN ep.status = N'going' THEN 1 ELSE 0 END) AS going_count,
    SUM(CASE WHEN ep.status = N'interested' THEN 1 ELSE 0 END) AS interested_count
FROM dbo.events AS e
LEFT JOIN dbo.event_participants AS ep ON ep.event_id = e.id
WHERE e.is_deleted = 0
GROUP BY e.id, e.title, e.location_text, e.event_start, e.event_end, e.status
ORDER BY e.event_start ASC;
GO

SELECT provider_id, business_name, avg_rating, review_count, rating_rank
FROM dbo.vw_top_rated
ORDER BY rating_rank ASC;
GO

SELECT
    p.id AS provider_id,
    p.business_name,
    p.avg_rating AS stored_avg_rating,
    dbo.fn_avg_rating(p.id) AS calculated_avg_rating,
    CASE WHEN p.avg_rating = dbo.fn_avg_rating(p.id) THEN N'UYUMLU' ELSE N'FARKLI' END AS consistency_check
FROM dbo.providers AS p
WHERE p.is_deleted = 0
ORDER BY p.id ASC;
GO

SELECT
    r.id AS review_id,
    r.booking_id,
    p.business_name AS provider_name,
    u.full_name AS reviewer_name,
    r.rating,
    r.comment,
    r.created_at
FROM dbo.reviews AS r
INNER JOIN dbo.providers AS p ON p.id = r.provider_id
INNER JOIN dbo.users AS u ON u.id = r.reviewer_id
WHERE r.is_deleted = 0
ORDER BY r.created_at DESC;
GO

-- Alt sorgu: Genel ortalamanın üzerinde puan almış değerlendirmeler
SELECT
    r.id AS review_id,
    p.business_name AS provider_name,
    r.rating,
    r.comment
FROM dbo.reviews AS r
INNER JOIN dbo.providers AS p ON p.id = r.provider_id
WHERE r.is_deleted = 0
  AND r.rating > (SELECT AVG(CAST(rating AS DECIMAL(5,2))) FROM dbo.reviews WHERE is_deleted = 0)
ORDER BY r.rating DESC, r.id ASC;
GO

-- UPDATE örneği: Bir gönderinin başlığını güncelleme
UPDATE dbo.posts
SET title = N'Fırat Kampüs Çevresi Kayıp Tekir Kedi (Güncellendi)'
WHERE title = N'Fırat Kampüs Çevresi Kayıp Tekir Kedi'
  AND is_deleted = 0;
GO

-- DELETE örneği: İptal edilen/istenmeyen bir etkinlik katılım kaydını silme
DELETE FROM dbo.event_participants
WHERE status = N'interested'
  AND event_id = (SELECT TOP (1) id FROM dbo.events WHERE title = N'Hafta Sonu Pati Yürüyüşü');
GO
