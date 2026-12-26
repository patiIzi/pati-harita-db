# Rapor Bölümü: Nurşin

Sorumlu olunan modüller: **Topluluk** ve **Değerlendirme / Sıralama**.  
Dosyalar: `sql/04_community.sql`, `sql/06_advanced_nursin.sql`, `sql/seed/03_seed_community.sql`, `sql/queries/nursin_queries.sql`, `docs/er-diagram.md`, `frontend/index.html`.

## 1. Kapsam
Bu bölüm topluluk etkileşimi ve hizmet sonrası değerlendirme akışını kapsar:
- **Topluluk:** `posts`, `comments`, `likes`, `events`, `event_participants`.
- **Değerlendirme ve sıralama:** `reviews` tablosu ve sağlayıcı puan senkronizasyonu (`providers.avg_rating`, `review_count`).
- **İleri seviye nesneler ve dokümantasyon:** `sp_add_review`, `trg_update_avg_rating`, `fn_avg_rating`, `vw_top_rated`, E-R diyagramı taslağı (`docs/er-diagram.md`) ve sözleşme uyumu (`docs/schema-contract.md`).
- **Arayüz ve API notu:** `frontend/index.html` depoda mevcuttur; `api/` klasörü bu depoda yer almamaktadır.

Zaman damgaları ortak kurallara uyar (`DATETIME2(0)`, `created_at` ve `updated_at` için `NOT NULL DEFAULT SYSDATETIME()`; `UPDATE` işlemlerinde `updated_at` ayrıca güncellenir).

## 2. Şema
| Tablo | Amaç | Temel Alanlar / Not |
| :--- | :--- | :--- |
| `posts` | Topluluk gönderileri | `id`, `user_id`, içerik, `is_deleted`, `created_at`, `updated_at` |
| `comments` | Gönderi yorumları | `id`, `post_id`, `user_id`, yanıt zinciri, soft delete |
| `likes` | Gönderi beğenileri | `post_id`, `user_id`, mükerrer beğeni engeli |
| `events` | Topluluk etkinlikleri | `id`, `organizer_id`, etkinlik bilgileri ve zaman damgaları |
| `event_participants` | Etkinlik katılımları | `event_id`, `user_id`, katılım durumu |
| `reviews` | Hizmet sonrası puan ve yorum | `booking_id` (`UNIQUE`), `rating`, `comment`, soft delete |

### Tasarım kararları
- **Sözleşme ve kurulum sırası:** `01`–`05` şema betikleri ve `seed/01`–`seed/04` verileri `06_advanced_*.sql` nesnelerinden önce çalışır; `USE pati_db;`, `providers.business_name` ve `services -> provider_id` eşleşmesi `docs/schema-contract.md` ile hizalanmıştır.
- **Puan senkronizasyonu:** `providers.avg_rating` ve `review_count` harita/liste hızı için tutulur; tutarlılık `trg_update_avg_rating` ile sağlanır.
- **Soft delete:** `is_deleted = 1` kayıtlar puan ortalamasına ve aktif görünümlere dahil edilmez.
- **İsimlendirme:** Tablolar çoğul ve `snake_case`, PK `id`, FK `<tablo_tekil>_id`, nesne önekleri `sp_`, `fn_`, `trg_`, `vw_`.

## 3. Kısıtlar ve indeksler
| Tür | Nesne / Kısıt | Amaç |
| :--- | :--- | :--- |
| Birincil anahtar | `pk_posts`, `pk_comments`, `pk_events`, `pk_reviews` | Satır kimliği (`INT IDENTITY(1,1)`) |
| Benzersizlik | `uq_likes_post_user`, `uq_event_participants`, `uq_reviews_booking` | Mükerrer beğeni, katılım ve randevu başına tek yorum engeli |
| Yabancı anahtar | `fk_comments_post`, `fk_likes_post`, `fk_reviews_booking` | Referans bütünlüğü (`reviews -> bookings -> services -> providers`) |
| Kontrol (`CHECK`) | `ck_reviews_rating` | Puan aralığı doğrulaması |
| Varsayılan | `is_deleted = 0`, zaman damgaları | Varsayılan durum ve `SYSDATETIME()` |
| İndeks | `ix_comments_post_id`, `ix_reviews_booking_id` | FK ve listeleme sorgularında erişim hızı |

## 4. İş akışı ve veri bütünlüğü kuralları
- **Tamamlanmış randevu zinciri:** Yalnızca tamamlanmış ve ilgili kullanıcıya ait rezervasyonlara yorum girilebilir.
- **Mükerrer ve aralık kontrolü:** Aynı randevuya ikinci yorum veya geçersiz puan engellenir.
- **KVKK ve gizlilik:** Hassas alanlar kapsam dışı tutulur; silme yerine soft delete (`is_deleted`) tercih edilir.

## 5. İşlem, tetikleyici, fonksiyon ve görünüm (`sql/06_advanced_nursin.sql`)

### 5.1 `sp_add_review`: yorum kaydı ve puan güncellemesini tek transaction'da yürütme
Yetki, randevu tamamlanma durumu, mükerrer yorum ve puan aralığını doğrular; `SET XACT_ABORT ON` ve `TRY/CATCH` ile hata durumunda `ROLLBACK` ve `THROW` çalıştırır.

| Hata Kodu | Anlamı |
| :--- | :--- |
| `50040` | Puan 1 ile 5 arasında olmalıdır. |
| `50041` | Geçerli bir randevu (`booking`) veya hizmet bulunamadı. |
| `50042` | Yalnızca kendi randevunuza değerlendirme ekleyebilirsiniz. |
| `50043` | Değerlendirme yalnızca tamamlanmış randevular için eklenebilir. |
| `50044` | Bu randevu için zaten aktif bir değerlendirme bulunuyor. |

### 5.2 `trg_update_avg_rating`: sağlayıcı puan senkronizasyonu
`reviews` üzerindeki `INSERT`, `UPDATE`, `DELETE` işlemlerinden sonra ilgili sağlayıcının `avg_rating` ve `review_count` alanlarını `is_deleted = 0` kayıtlar üzerinden yeniden hesaplar.

### 5.3 `fn_avg_rating` ve `vw_top_rated`
- `fn_avg_rating(@provider_id)`: İlgili sağlayıcının aktif (`is_deleted = 0`) yorum ortalamasını döndürür.
- `vw_top_rated`: Ortalama puan ve yorum sayısına göre sağlayıcı sıralama görünümü sunar.

## 6. Örnek sorgular (`sql/queries/nursin_queries.sql`)
| Kod | İçerik |
| :--- | :--- |
| `N1` | `sp_add_review` ile başarılı yorum ekleme ve sağlayıcı puan kontrolü |
| `N2` | Hatalı/mükerrer çağrıda `50040`–`50044` ve `ROLLBACK` doğrulaması |
| `N3` | Çoklu `JOIN`: gönderi, yorum ve beğeni özetleri |
| `N4` | Alt sorgu: ortalamanın üzerinde puana sahip sağlayıcılar |
| `N5` | Tutarlılık: `providers.avg_rating` ile `dbo.fn_avg_rating(p.id)` karşılaştırması |
| `N6` | Kontrollü `UPDATE` / `DELETE` (`ROLLBACK` ile geri alma) |

## 7. Ekran görüntüsü için sorgular
- **Ekran görüntüsü 1 (`12-yorum-basarili.png`):** Başarılı `sp_add_review` çağrısı ve `providers` puan güncellemesi.
  > ![Başarılı değerlendirme ve puan güncellemesi](img/12-yorum-basarili.png)
- **Ekran görüntüsü 2 (`13-yorum-hatasi.png`):** Hata kodu (`50040`–`50044`) ve `ROLLBACK` doğrulaması.
  > ![sp_add_review hata ve rollback testi](img/13-yorum-hatasi.png)
- **Ekran görüntüsü 3 (`14-top-rated.png`):** `vw_top_rated` ve `fn_avg_rating` doğrulama çıktısı.
  > ![vw_top_rated ve fn_avg_rating doğrulaması](img/14-top-rated.png)

```sql
USE pati_db;
SELECT p.id, p.business_name, p.avg_rating, p.review_count, dbo.fn_avg_rating(p.id) AS fn_avg
FROM dbo.providers AS p
ORDER BY p.id;

SELECT TOP 10 provider_id, business_name, avg_rating, review_count
FROM dbo.vw_top_rated
ORDER BY avg_rating DESC, review_count DESC; 
```
 
## 8. Rol ve erişim notları
- Uygulama katmanı yalnızca tanımlı rollere göre çalışır; yorum ve topluluk kayıtlarında fiziksel silme yerine `is_deleted` bayrağı esas alınır.

## 9. Sınırlamalar
- Eşzamanlı yorum ekleme ve soft-delete geçişlerinde kilit/sıralama sırası yoğun yük altında yeniden test edilmelidir.
- Ortak teslimde `busra.md`, `ikra.md` ve `nursin.md` birleştirilerek son kontrol yapılır.

## 10. Repo ve proje tarafı kontrol / sonraki aşama
- **SQL nesne ve sorgu dosyaları:** `sql/06_advanced_nursin.sql` (`sp_add_review`, `fn_avg_rating`, `trg_update_avg_rating`, `vw_top_rated`), `sql/seed/03_seed_community.sql` ve `sql/queries/nursin_queries.sql` dosyalarında eksik parça bırakılmamalıdır; aksi halde rapordaki `N1`–`N6` kodları sahada karşılıksız kalır.
- **E-R diyagramı ve harita/API:** `docs/er-diagram.md` ile `frontend/` tarafının API bağlantısı (depoda `api/` klasörünün bulunmadığı notu dahil) son birleştirmede ekipçe teyit edilmelidir.
- **Ek özellik (kapsam dışı / sonraki aşama):** Puan ve sıralama sisteminde ağırlıklı ortalama, `RANK()` / `ROW_NUMBER()` ve konum birleşimi çekirdek teslimden sonraki aşamada ele alınacaktır.
