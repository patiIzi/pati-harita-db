# Rapor Bölümü: Nurşin

## 1. Kapsam ve Sorumluluk Dağılımı
Bu bölüm; **Pati İzi** projesinde sorumluluğumda bulunan **Topluluk**, **Etkinlik** ve **Hizmet Sonrası Değerlendirme** modüllerinin veritabanı tasarımını, ileri düzey T-SQL nesnelerini, örnek veri kurgusunu, doğrulama sorgularını ve teslim notlarını ayrıntılı olarak ele alır.

- **Tablo betiği:** `sql/04_community.sql` (`posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`)
- **İleri düzey T-SQL:** `sql/06_advanced_nursin.sql` (`sp_add_review`, `fn_avg_rating`, `trg_update_avg_rating`, `vw_top_rated`)
- **Örnek veri (seed):** `sql/seed/03_seed_community.sql`
- **Sorgular:** `sql/queries/nursin_queries.sql`
- **Ek doküman ve arayüz:** `docs/er-diagram.md` (5 modül / 23 tablo Mermaid taslağı), `frontend/index.html`
- **Depo durumu:** Bu depoda `api/` klasörü bulunmamaktadır; `frontend/index.html` mevcuttur.

## 2. Şema ve Tasarım Kararları
### 2.1 Tablolar ve roller
- `posts`: Kullanıcıların paylaştığı topluluk gönderileri (`user_id` -> `users.id`). Soft delete ve zaman damgası standartlarıyla uyumludur.
- `comments`: Gönderilere yapılan yorumlar (`post_id` -> `posts.id`, `user_id` -> `users.id`). `parent_comment_id` öz-ilişkisi sayesinde yanıt zinciri (thread) kurulabilir.
- `likes`: Gönderi ve yorum beğenileri (`user_id` -> `users.id`, `post_id` / `comment_id`). Aynı kullanıcının aynı hedefe mükerrer beğeni atmasını engelleyen tekillik kurallarıyla korunur.
- `events`: Topluluk etkinlikleri (`organizer_id` -> `users.id`). Tarih, konum/açıklama ve organizatör bilgisini taşır.
- `event_participants`: Etkinlik katılım kayıtları (`event_id` -> `events.id`, `user_id` -> `users.id`).
- `reviews`: Hizmet sonrası değerlendirmeler (`booking_id` -> `bookings.id` `UNIQUE`, `provider_id` -> `providers.id`, `reviewer_id` -> `users.id`).

### 2.2 Şema sözleşmesi (`docs/schema-contract.md`) hizalaması
- Commit `1554d75` kapsamında `USE pati_db;` bağlamı, `providers.business_name` kullanımı ve `services` üzerinden `provider_id` eşleşmesi sözleşmeyle birebir uyumlu hale getirilmiştir.
- İsimlendirme kuralları (`snake_case`, çoğul tablo adları, `sp_` / `fn_` / `trg_` / `vw_` önekleri) korunmuştur.

## 3. Kısıtlar, Silme Kuralları ve Modüller Arası Bağımlılıklar
- **Tek değerlendirme kuralı:** `reviews.booking_id` üzerindeki `UNIQUE` kısıtı, tamamlanmış tek bir randevuya birden fazla puan/yorum girilmesini engeller.
- **Sağlayıcı puan senkronizasyonu:** `providers.avg_rating` ve `providers.review_count` sütunları `03_care_booking.sql` tarafında tanımlıdır; `trg_update_avg_rating` ile güncellenir.
- **Soft delete uyumu:** `is_deleted` ile işaretlenen kayıtlar ortalama hesaplarında ve aktif listelemelerde hariç tutulur.
- **Bağımlılık zinciri:** `reviews` -> `bookings` -> `services` -> `providers` zinciri bozulmadan doğrulama yapılır.

## 4. İleri Düzey T-SQL Nesneleri (`sql/06_advanced_nursin.sql`)
### 4.1 `sp_add_review` (Transaction ve Hata Yönetimi)
- Yalnızca tamamlanmış ve ilgili kullanıcıya ait randevular için değerlendirme kaydı açar.
- Tüm doğrulama ve yazma adımları tek `TRANSACTION` içinde yürütülür; hata anında `ROLLBACK` uygulanır.
- Geçersiz randevu, yetkisiz kullanıcı, mükerrer yorum veya aralık dışı puan gibi durumlarda `50040`–`50044` aralığında `THROW` hata kodları üretir.

### 4.2 `fn_avg_rating`
- Belirtilen sağlayıcı için silinmemiş (`is_deleted = 0`) yorumların aritmetik ortalamasını döndürür.
- Yorum bulunmayan sağlayıcılarda `NULL` / `0` davranışını çağrı sözleşmesine göre güvenli yönetir.

### 4.3 `trg_update_avg_rating`
- `reviews` üzerindeki `INSERT`, `UPDATE` ve `DELETE` (veya soft-delete) işlemlerinden sonra tetiklenir.
- İlgili sağlayıcının `avg_rating` ve `review_count` alanlarını güncel tutarak okuma maliyetini düşürür.

### 4.4 `vw_top_rated`
- `providers` ve puan metriklerini (`business_name`, `avg_rating`, `review_count`, sıralama) raporlama ve arayüz tüketimi için tek görünümde toplar.

## 5. Seed Kurgusu ve Doğrulama Sorguları
- **`sql/seed/03_seed_community.sql`:** Gönderiler, iç içe yorumlar, beğeniler, etkinlikler, katılımlar ve değerlendirmeleri kurulum sırasına uygun (trigger çakışması olmadan) yükler.
- **`sql/queries/nursin_queries.sql`:** `JOIN` özetleri, `fn_avg_rating` ve `vw_top_rated` tutarlılık kontrolleri, alt sorgular (subquery) ile kontrollü `UPDATE` / `DELETE` senaryolarını içerir.

## 6. Test Senaryoları ve Sunum / Ekran Görüntüsü Sorguları
- **Pozitif senaryo:** Tamamlanmış randevuya `sp_add_review` çağrısı -> `reviews` kaydı -> `trg_update_avg_rating` sonrası `providers.avg_rating` ve `review_count` artışı.
- **Negatif senaryolar:** Tamamlanmamış randevu, başka kullanıcıya ait randevu ve ikinci yorum denemelerinde `50040`–`50044` hatası ve `ROLLBACK` doğrulaması.
- **Görsel / kontrol sorguları:**
  - `SELECT TOP 10 provider_id, business_name, avg_rating, review_count FROM vw_top_rated ORDER BY avg_rating DESC, review_count DESC;
  - `SELECT p.id, p.business_name, p.avg_rating, p.review_count, dbo.fn_avg_rating(p.id) AS fn_avg FROM providers p;

## 7. Sınırlamalar, Ek Özellik ve Teslim Notları
- **E-R diyagramı:** `docs/er-diagram.md` eklendi; `README.md` karşılama tablosundaki ortak satır güncellemesi ekip onayıyla yapılır.
- **Ek özellik (Puan ve Sıralama Sistemi):** Ağırlıklı skor formülü, `RANK()` / `ROW_NUMBER()` ve konum birleşimi kapsamı ekip kararıyla faz/ek bölüm olarak ele alınır.
- **Ortak rapor birleştirme:** `busra.md`, `ikra.md` ve `nursin.md` son gün ortak raporda birleştirilip sunum provası yapılacaktır.
