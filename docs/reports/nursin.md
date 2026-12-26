# Nurşin İşikten – Görev Raporu

## 1. Görev Kapsamım

Pati İzi projesinde benim sorumlu olduğum bölüm Topluluk ile Değerlendirme ve Sıralama modülleridir. Bu kapsamda kullanıcıların gönderi paylaşabilmesi, gönderilere yorum yazabilmesi, yorumlara yanıt verebilmesi, gönderi ve yorumları beğenebilmesi ve etkinliklere katılabilmesi için gerekli veritabanı yapısını hazırladım.

Ayrıca tamamlanmış rezervasyonlardan sonra kullanıcıların hizmet sağlayıcılara puan ve yorum verebilmesi için değerlendirme sistemi geliştirdim. Yeni değerlendirme eklendiğinde sağlayıcının ortalama puanının ve değerlendirme sayısının otomatik güncellenmesini sağladım.

Sorumlu olduğum dosyalar şunlardır:

- `sql/04_community.sql`
- `sql/06_advanced_nursin.sql`
- `sql/seed/03_seed_community.sql`
- `sql/queries/nursin_queries.sql`
- `api/server.js`
- `docs/reports/nursin.md`

## 2. Topluluk Modülü

Topluluk modülünde aşağıdaki tabloları oluşturdum:

- `posts`: Kullanıcı gönderilerini tutar.
- `comments`: Gönderi yorumlarını ve yorum yanıtlarını tutar.
- `likes`: Gönderi ve yorum beğenilerini tutar.
- `events`: Topluluk etkinliklerini tutar.
- `event_participants`: Kullanıcıların etkinlik katılım durumlarını tutar.

`comments` tablosundaki `parent_comment_id` alanı sayesinde bir yorumun başka bir yoruma yanıt olması sağlanmıştır. `likes` tablosunda bir beğeni aynı anda yalnızca bir gönderiye veya yoruma ait olabilir. Bu kontrol `CK_likes_target` kısıtı ile yapılmıştır.

Aynı kullanıcının aynı gönderiyi veya yorumu birden fazla kez beğenmesini önlemek için filtrelenmiş benzersiz indeksler kullanılmıştır:

- `UX_likes_user_post`
- `UX_likes_user_comment`

Etkinlik katılımlarında aynı kullanıcının aynı etkinliğe tekrar kaydolmasını önlemek için `(event_id, user_id)` alanları üzerinde benzersizlik kısıtı oluşturulmuştur.

## 3. Değerlendirme ve Sıralama Modülü

Değerlendirme kayıtları `reviews` tablosunda tutulmaktadır. Bu tabloda rezervasyon, sağlayıcı, değerlendirmeyi yapan kullanıcı, puan ve yorum bilgileri bulunmaktadır.

Bir rezervasyona yalnızca bir değerlendirme yapılabilmesi için `booking_id` alanına `UNIQUE` kısıtı eklenmiştir. Puan değerinin 1 ile 5 arasında olması ise `CK_reviews_rating` kontrolüyle sağlanmıştır.

Değerlendirme ekleme işleminde şu kontroller yapılmaktadır:

1. Puanın 1–5 arasında olup olmadığı kontrol edilir.
2. Rezervasyonun geçerli olup olmadığı kontrol edilir.
3. Kullanıcının rezervasyon sahibi olup olmadığı kontrol edilir.
4. Rezervasyonun tamamlanmış olması kontrol edilir.
5. Aynı rezervasyona daha önce aktif değerlendirme eklenip eklenmediği kontrol edilir.

Bu işlemler `dbo.sp_add_review` saklı yordamında gerçekleştirilmiştir.

## 4. SQL Sorguları

Topluluk gönderilerini yorum ve beğeni sayılarıyla birlikte listelemek için aşağıdaki sorguyu kullandım:

```sql
SELECT
    p.id AS post_id,
    p.post_type,
    p.title,
    u.full_name AS author_name,
    COUNT(DISTINCT CASE WHEN c.is_deleted = 0 THEN c.id END)
        AS comment_count,
    COUNT(DISTINCT l.id) AS like_count,
    p.created_at
FROM dbo.posts AS p
INNER JOIN dbo.users AS u ON u.id = p.user_id
LEFT JOIN dbo.comments AS c ON c.post_id = p.id
LEFT JOIN dbo.likes AS l ON l.post_id = p.id
WHERE p.is_deleted = 0
GROUP BY
    p.id,
    p.post_type,
    p.title,
    u.full_name,
    p.created_at
ORDER BY p.created_at DESC;
```

Yorumları ve yorum beğenilerini listelemek için:

```sql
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
GROUP BY
    c.post_id,
    c.id,
    c.parent_comment_id,
    u.full_name,
    c.body,
    c.created_at
ORDER BY c.post_id, c.created_at;
```

En yüksek puanlı sağlayıcıları listelemek için:

```sql
SELECT
    provider_id,
    business_name,
    avg_rating,
    review_count,
    rating_rank
FROM dbo.vw_top_rated
ORDER BY rating_rank ASC;
```

Genel ortalamanın üzerinde puan alan değerlendirmeleri bulmak için alt sorgu kullandım:

```sql
SELECT
    r.id AS review_id,
    p.business_name AS provider_name,
    r.rating,
    r.comment
FROM dbo.reviews AS r
INNER JOIN dbo.providers AS p
    ON p.id = r.provider_id
WHERE r.is_deleted = 0
  AND r.rating >
  (
      SELECT AVG(CAST(rating AS DECIMAL(5,2)))
      FROM dbo.reviews
      WHERE is_deleted = 0
  )
ORDER BY r.rating DESC;
```

### 4.1. Sorguların Açıklaması

İlk sorguda gönderiler, gönderiyi oluşturan kullanıcılar, yorumlar ve beğeniler birleştirilmiştir. `COUNT` fonksiyonları kullanılarak her gönderinin yorum ve beğeni sayısı hesaplanmıştır.

İkinci sorguda yorumlar, yorumları yazan kullanıcılar ve yorum beğenileri listelenmiştir. `parent_comment_id` alanı kullanılarak yorumun başka bir yoruma yanıt olup olmadığı görülebilmektedir.

Üçüncü sorguda `vw_top_rated` görünümü kullanılarak sağlayıcılar puan sırasına göre listelenmiştir.

Son sorguda ise alt sorgu kullanılmıştır. Önce aktif değerlendirmelerin genel ortalaması hesaplanmış, ardından bu ortalamanın üzerinde puan alan değerlendirmeler listelenmiştir.

## 5. Saklı Yordam, Fonksiyon, Trigger ve View

### 5.1. `sp_add_review`

`sp_add_review` saklı yordamını tamamlanmış rezervasyonlara değerlendirme eklemek için hazırladım. Yordam çalışmadan önce puan aralığını, rezervasyonun geçerli olup olmadığını, kullanıcının rezervasyon sahibi olup olmadığını, rezervasyon durumunu ve aynı rezervasyona daha önce değerlendirme yapılıp yapılmadığını kontrol eder.

Değerlendirme ekleme işlemi için kullanılan örnek çağrı:

```sql
EXEC dbo.sp_add_review
    @booking_id = 6,
    @reviewer_id = 2,
    @rating = 5,
    @comment = N'Tekrar yorum testi.';
```

6 numaralı rezervasyon için daha önce aktif değerlendirme bulunduğundan aşağıdaki hata alınmıştır:

```text
Bu randevu için zaten aktif bir değerlendirme bulunuyor.
```

Bu test sonucunda aynı rezervasyona ikinci kez değerlendirme eklenmesi engellenmiştir.

### 5.2. `fn_avg_rating`

`fn_avg_rating` fonksiyonu, verilen sağlayıcının aktif değerlendirmelerinin ortalamasını hesaplar. `is_deleted = 1` olan değerlendirmeler hesaplamaya dahil edilmez.

```sql
SELECT
    p.id,
    p.business_name,
    dbo.fn_avg_rating(p.id) AS calculated_avg_rating
FROM dbo.providers AS p
ORDER BY p.id;
```

### 5.3. `trg_update_avg_rating`

`trg_update_avg_rating` tetikleyicisi `reviews` tablosundaki `INSERT`, `UPDATE` ve `DELETE` işlemlerinden sonra çalışır. İlgili sağlayıcının aktif değerlendirmelerini yeniden hesaplar ve `providers` tablosundaki `avg_rating` ile `review_count` alanlarını günceller.

Bu sayede sağlayıcı puanlarının elle değiştirilmesine gerek kalmaz ve değerlendirme kayıtlarıyla sağlayıcı bilgileri arasında tutarlılık sağlanır.

### 5.4. `vw_top_rated`

`vw_top_rated` görünümü, silinmemiş sağlayıcıları ortalama puanlarına ve değerlendirme sayılarına göre sıralar.

```sql
SELECT
    provider_id,
    business_name,
    avg_rating,
    review_count,
    rating_rank
FROM dbo.vw_top_rated
ORDER BY rating_rank ASC;
```

Bu görünüm API’deki `/providers/top-rated` endpointinde kullanılmıştır.

## 6. Transaction ve Testler

Değerlendirme ekleme işleminde birden fazla kontrol ve veritabanı değişikliği bulunduğu için transaction yapısı kullanılmıştır. İşlem başarılı olduğunda `COMMIT`, hata oluştuğunda ise `ROLLBACK` uygulanır.

```sql
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.reviews
        (booking_id, provider_id, reviewer_id, rating, comment)
    VALUES
        (6, 8, 2, 5, N'Transaction testi.');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;
```

Bu testte 6 numaralı rezervasyon daha önce değerlendirilmiş olduğu için hata oluşmuştur. Hata nedeniyle transaction geri alınmış ve yeni kayıt eklenmemiştir.

## 7. Web API Çalışmalarım

Veritabanı işlemlerinin uygulama üzerinden gösterilebilmesi için Node.js ve Express kullanarak bir Web API hazırladım. API, `mssql` paketi aracılığıyla SQL Server üzerindeki `pati_db` veritabanına bağlanmaktadır.

API dosyaları aşağıdaki klasörde bulunmaktadır:

```text
api/
├── package.json
├── package-lock.json
└── server.js
```

Veritabanı bağlantı bilgilerinin güvenli tutulması için `.env` dosyası kullanılmıştır. Bu dosya `.gitignore` içine eklenmiş ve GitHub’a gönderilmemiştir.

### 7.1. API Endpointleri

| HTTP metodu | Endpoint | Açıklama |
|---|---|---|
| `GET` | `/health` | API ve SQL Server bağlantısını kontrol eder. |
| `GET` | `/posts` | Aktif topluluk gönderilerini listeler. |
| `GET` | `/providers/top-rated` | En yüksek puanlı sağlayıcıları listeler. |
| `POST` | `/reviews` | `sp_add_review` yordamını çalıştırarak değerlendirme ekler. |

### 7.2. API Bağlantı Testi

Aşağıdaki komutla API ve veritabanı bağlantısını test ettim:

```bash
curl http://localhost:3000/health
```

Test sonucunda aşağıdaki cevap alınmıştır:

```json
{
  "status": "ok",
  "database": "connected"
}
```

Bu sonuç, API’nin çalıştığını ve SQL Server üzerindeki `pati_db` veritabanına başarılı şekilde bağlandığını göstermektedir.

### 7.3. Gönderi Listeleme Testi

```bash
curl http://localhost:3000/posts
```

Bu endpoint üzerinden `posts` ve `users` tabloları birleştirilerek gönderi başlığı, içerik, gönderi türü, kullanıcı adı ve oluşturulma tarihi listelenmiştir.

Test sırasında aşağıdaki kayıtlar Türkçe karakterleri doğru şekilde görüntülenmiştir:

- Fırat Kampüs Çevresi Kayıp Tekir Kedi
- Kış Aylarında Sokak Canları İçin Mama Noktası
- Yuvaya Muhtaç 4 Aylık Kırma Köpek

### 7.4. Sağlayıcı Sıralama Testi

```bash
curl http://localhost:3000/providers/top-rated
```

Bu endpoint ile `vw_top_rated` görünümündeki sağlayıcılar puan sırasına göre listelenmiştir. Sonuçlarda sağlayıcı adı, ortalama puan, yorum sayısı ve sıralama bilgisi gösterilmiştir.

### 7.5. Değerlendirme Endpointi Testi

```bash
curl -X POST http://localhost:3000/reviews -H "Content-Type: application/json" -d "{\"booking_id\":6,\"reviewer_id\":2,\"rating\":5,\"comment\":\"Tekrar yorum testi.\"}"
```

6 numaralı rezervasyon daha önce değerlendirildiği için API aşağıdaki hata mesajını döndürmüştür:

```text
Bu randevu için zaten aktif bir değerlendirme bulunuyor.
```

Bu test, API’nin saklı yordamı doğru şekilde çalıştırdığını ve aynı rezervasyona ikinci aktif değerlendirme eklenmesini engellediğini göstermektedir.

## 8. Sonuç

Bu projede benim sorumlu olduğum Topluluk ve Değerlendirme modüllerini hazırladım. Topluluk tarafında gönderi, yorum, yanıt, beğeni ve etkinlik işlemlerini destekleyen tablolar oluşturdum.

Değerlendirme tarafında ise tamamlanmış rezervasyonlara puan verilmesini sağlayan `reviews` tablosunu, `sp_add_review` saklı yordamını, `fn_avg_rating` fonksiyonunu, `trg_update_avg_rating` tetikleyicisini ve `vw_top_rated` görünümünü geliştirdim.

Çalışma sırasında birincil anahtar, yabancı anahtar, `CHECK`, `UNIQUE`, filtrelenmiş indeks, `JOIN`, alt sorgu, transaction, `COMMIT` ve `ROLLBACK` yapılarını kullandım. Ayrıca Node.js ve Express ile hazırladığım API’nin SQL Server’a bağlandığını `/health` endpointi üzerinden test ettim.

Sonuç olarak kullanıcıların topluluk içerikleri oluşturabildiği, hizmet sağlayıcıları değerlendirebildiği ve sağlayıcıların puanlarına göre sıralanabildiği bir yapı elde edilmiştir.

