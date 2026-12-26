# Rapor Bölümü: Nurşin

## 1. Giriş, Kapsam ve Sorumluluk Dağılımı
Bu bölüm, Fırat Üniversitesi Veritabanı Laboratuvarı dönem projesi **Pati İzi** kapsamında sorumluluğumda bulunan **Topluluk**, **Etkinlik** ve **Hizmet Sonrası Değerlendirme** modüllerinin veritabanı tasarımını, T-SQL programlama nesnelerini, örnek veri kurgusunu, doğrulama/test senaryolarını, arayüz/dokümantasyon katkılarını ve teslim notlarını ayrıntılı olarak sunar.

- **Tablo betiği:** `sql/04_community.sql` (`posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`)
- **İleri düzey T-SQL betiği:** `sql/06_advanced_nursin.sql` (`sp_add_review`, `fn_avg_rating`, `trg_update_avg_rating`, `vw_top_rated`)
- **Örnek veri (seed):** `sql/seed/03_seed_community.sql`
- **Sorgular:** `sql/queries/nursin_queries.sql`
- **E-R diyagramı:** `docs/er-diagram.md` (5 modül ve 23 tablo için Mermaid taslağı)
- **Arayüz ve API durumu:** `frontend/index.html` depoda mevcuttur; `api/` klasörü bu depoda yer almamaktadır.

## 2. README.md ve Şema Sözleşmesi (`docs/schema-contract.md`) Uyumu
- **Kurulum sırası uyumu:** `01`–`05` şema betikleri ve `seed/01`–`seed/04` verileri, trigger yan etkileri oluşmadan `06_advanced_*.sql` nesnelerinden önce çalıştırılacak biçimde kurgulanmıştır.
- **İsimlendirme standartları:** Tablolar çoğul ve `snake_case`, birincil anahtarlar `id`, yabancı anahtarlar `<tablo_tekil>_id`, nesne önekleri `sp_` / `fn_` / `trg_` / `vw_` kuralına uygundur.
- **Sözleşme hizalaması (`1554d75`):** `USE pati_db;` bağlamı, `providers.business_name` kullanımı ve `services` üzerinden `provider_id` eşleşmesi `docs/schema-contract.md` ile birebir hizalanmıştır.
- **Veri bütünlüğü ve gizlilik:** Soft delete (`is_deleted`), zaman damgaları (`created_at`, `updated_at`) ve KVKK duyarlılığı gözetilmiştir.

## 3. Veritabanı Şeması ve Tasarım Kararları (`sql/04_community.sql`)
### 3.1 `posts` (Topluluk Gönderileri)
- Kullanıcıların Elazığ/evcil hayvan deneyimi, soru ve duyurularını tutar; `user_id` -> `users.id` ile ilişkilidir.
- Gönderi listelemelerinde aktif kayıt filtrelemesi ve `created_at` sıralaması desteklenir.

### 3.2 `comments` (Gönderi Yorumları ve Yanıt Zinciri)
- `post_id` -> `posts.id` ve `user_id` -> `users.id` yabancı anahtarlarına sahiptir.
- `parent_comment_id` öz-ilişkisi sayesinde iç içe yanıt (thread) yapısını normalizasyonu bozmadan taşır.

### 3.3 `likes` (Beğeniler)
- Kullanıcıların gönderi ve yorumlara verdiği beğenileri saklar; aynı kullanıcının aynı hedefe mükerrer beğeni üretmesini engelleyen tekillik kısıtlarıyla korunur.

### 3.4 `events` ve `event_participants` (Etkinlikler ve Katılımlar)
- `events`: Etkinlik başlığı, açıklaması, zamanı ve `organizer_id` -> `users.id` bilgisini tutar.
- `event_participants`: Etkinlik ile kullanıcı arasındaki çoka-çok ilişkiyi (`event_id`, `user_id`) kurar; çift kayıtları engeller.

### 3.5 `reviews` (Hizmet Sonrası Değerlendirmeler)
- `booking_id` -> `bookings.id` üzerinde `UNIQUE` kısıtı bulunur; böylece tek bir tamamlanmış rezervasyona yalnızca tek değerlendirme girilebilir.
- `provider_id` -> `providers.id` ve `reviewer_id` -> `users.id` ilişkileriyle denetlenebilirlik sağlanır.

## 4. Kısıtlar, Silme Kuralları ve Modüller Arası Bağımlılıklar
- **Sağlayıcı puan alanları:** `providers.avg_rating` ve `providers.review_count` sütunları `03_care_booking.sql` tarafında tanımlıdır; `trg_update_avg_rating` tarafından güncellenir.
- **Rezervasyon zinciri:** `reviews` -> `bookings` -> `services` -> `providers` zinciri, tamamlanmamış veya yetkisiz randevulara yorum düşülmesini engeller.
- **Soft delete davranışı:** `is_deleted = 1` olan kayıtlar ortalama puan hesabında ve aktif görünümlerde dikkate alınmaz.

## 5. İleri Düzey T-SQL Nesneleri (`sql/06_advanced_nursin.sql`)
### 5.1 `sp_add_review` (Transaction ve Hata Kodları)
- Yalnızca tamamlanmış ve ilgili kullanıcıya ait randevular için değerlendirme kaydı açar.
- Tüm doğrulama ve yazma adımları tek `TRANSACTION` bloğunda yürütülür; herhangi bir ihlalde `ROLLBACK` uygulanır.
- Geçersiz/eksik randevu, yetkisiz kullanıcı, mükerrer yorum veya geçersiz puan aralıklarında `50040`–`50044` aralığında `THROW` hata kodları üretir.

### 5.2 `fn_avg_rating` (Skaler Ortalama Fonksiyonu)
- İlgili sağlayıcı için silinmemiş (`is_deleted = 0`) yorumların puan ortalamasını hesaplar.
- Hiç yorumu olmayan sağlayıcılarda çağrı sözleşmesine uygun güvenli sonuç döndürür.

### 5.3 `trg_update_avg_rating` (Senkronizasyon Trigger'ı)
- `reviews` üzerindeki `INSERT`, `UPDATE` ve `DELETE` işlemlerinin ardından tetiklenir.
- Sağlayıcının `avg_rating` ve `review_count` kolonlarını güncel tutarak okuma sorgularının yükünü azaltır.

### 5.4 `vw_top_rated` (Sıralama Görünümü)
- `providers.business_name`, `avg_rating`, `review_count` ve sıralama bilgisini tek bir görünümde sunar; rapor ve arayüz tüketimini sadeleştirir.

## 6. Seed Kurgusu ve Doğrulama Sorguları
- **`sql/seed/03_seed_community.sql`:** Gönderiler, iç içe yorumlar, beğeniler, etkinlikler, katılımlar ve değerlendirmeleri kurulum sırasına uygun şekilde yükler.
- **`sql/queries/nursin_queries.sql`:** Çoklu `JOIN` özetleri, alt sorgular (subquery), `fn_avg_rating` ile `providers.avg_rating` / `vw_top_rated` tutarlılık kontrolleri ve kontrollü `UPDATE` / `DELETE` örnekleri içerir.

## 7. Test Senaryoları ve Ekran Görüntüsü / Sunum Sorguları
- **Pozitif senaryo:** Tamamlanmış ve kullanıcıya ait randevu için `sp_add_review` -> `reviews` kaydı -> `trg_update_avg_rating` sonrası `providers.avg_rating` ve `review_count` güncellemesi.
- **Negatif senaryolar:** Tamamlanmamış randevu, başka kullanıcıya ait randevu, mükerrer yorum ve aralık dışı puan denemelerinde `50040`–`50044` hatası ve `ROLLBACK` doğrulaması.
- **Sunum kontrol sorguları:**
  - `SELECT TOP 10 provider_id, business_name, avg_rating, review_count FROM vw_top_rated ORDER BY avg_rating DESC, review_count DESC;
  - `SELECT p.id, p.business_name, p.avg_rating, p.review_count, dbo.fn_avg_rating(p.id) AS fn_avg FROM providers p;

## 8. Sınırlamalar, Ek Özellik ve Ortak Teslim Notları
- **E-R diyagramı:** `docs/er-diagram.md` eklendi; `README.md` karşılama tablosundaki ortak satır güncellemesi ekip onayıyla yapılır.
- **Ek özellik (Puan ve Sıralama Sistemi):** `README.md` kapsamındaki ağırlıklı puan formülü, `RANK()` / `ROW_NUMBER()` ve konum birleşimi ekip kararıyla ek/faz kapsamı olarak değerlendirilir.
- **Ortak rapor birleştirme:** `busra.md`, `ikra.md` ve `nursin.md` final teslimde birleştirilip sunum provası yapılacaktır.

- **Ekran görüntüleri:**
  - ![Başarılı değerlendirme ve puan güncellemesi](img/12-yorum-basarili.png)
  - ![sp_add_review hata ve rollback testi](img/13-yorum-hatasi.png)
  - ![vw_top_rated ve fn_avg_rating doğrulaması](img/14-top-rated.png)
