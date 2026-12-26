# Rapor Bölümü: Nurşin

## 1. Kapsam
- **Topluluk:** `posts`, `comments`, `likes`, `events`, `event_participants`.
- **Değerlendirme ve Sıralama:** `reviews` tablosu ve sağlayıcı puan senkronizasyonu (`providers.avg_rating`, `review_count`).
- **İleri seviye SQL ve dokümantasyon:** Transaction'lı yorum prosedürü (`sp_add_review`), ortalama fonksiyonu (`fn_avg_rating`), senkronizasyon trigger'ı (`trg_update_avg_rating`), sıralama görünümü (`vw_top_rated`), E-R diyagramı taslağı (`docs/er-diagram.md`) ve sözleşme uyumu (`docs/schema-contract.md`).
- **Arayüz ve API notu:** `frontend/index.html` depoda mevcuttur; `api/` klasörü bu depoda yer almamaktadır.

| Bileşen | Dosya / Nesne | Sorumluluk |
| :--- | :--- | :--- |
| Tablo betiği | `sql/04_community.sql` | `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews` |
| İleri düzey T-SQL | `sql/06_advanced_nursin.sql` | `sp_add_review`, `fn_avg_rating`, `trg_update_avg_rating`, `vw_top_rated` |
| Seed verisi | `sql/seed/03_seed_community.sql` | Topluluk ve değerlendirme başlangıç kayıtları |
| Sorgular | `sql/queries/nursin_queries.sql` | Çoklu `JOIN`, alt sorgu, tutarlılık ve kontrollü DML örnekleri |
| E-R diyagramı | `docs/er-diagram.md` | 5 modül ve 23 tablo için Mermaid taslağı |

## 2. Şema
| Tablo | Amaç | Temel Alanlar / Not |
| :--- | :--- | :--- |
| `posts` | Topluluk gönderileri | `id`, kullanıcı/içerik, `is_deleted`, `created_at`, `updated_at` |
| `comments` | Gönderi yorumları | `id`, `post_id`, yanıt zinciri, soft delete |
| `likes` | Gönderi beğenileri | Mükerrer beğeni engeli |
| `events` | Topluluk etkinlikleri | Etkinlik bilgileri ve zaman damgaları |
| `event_participants` | Etkinlik katılımları | `event_id` ve kullanıcı eşleşmeleri |
| `reviews` | Hizmet sonrası puan ve yorum | `booking_id`, `rating`, `comment`, soft delete |

### Tasarım kararları
- **Kurulum ve sözleşme uyumu:** `01`–`05` şema betikleri ve `seed/01`–`seed/04` verileri `06_advanced_*.sql` nesnelerinden önce çalışır; `USE pati_db;`, `providers.business_name` ve `services -> provider_id` eşleşmesi `docs/schema-contract.md` (`1554d75`) ile hizalanmıştır.
- **`providers.avg_rating` ve `review_count` senkronizasyonu:** Harita ve listeleme hızı için tutulur; tutarlılık `trg_update_avg_rating` trigger'ı ile sağlanır.
- **Soft delete:** `is_deleted = 1` kayıtlar ortalama puan hesabında ve aktif görünümlerde dışlanır.
- **İsimlendirme:** Tablolar çoğul ve `snake_case`, PK `id`, FK `<tablo_tekil>_id`, nesne önekleri `sp_` / `fn_` / `trg_` / `vw_`.

## 3. Kısıtlar
- **Rezervasyon zinciri:** `reviews -> bookings -> services -> providers` bağlantısı tamamlanmamış veya başka kullanıcıya ait randevulara yorum düşülmesini engeller.
- **Mükerrer ve aralık kontrolleri:** Tekrarlayan yorum ve geçersiz puan değerleri prosedür/kısıt seviyesinde engellenir.
- **KVKK ve zaman damgaları:** `created_at`, `updated_at` ve gizlilik kuralları gözetilir.

## 4. Transaction, trigger, function ve view (`sql/06_advanced_nursin.sql`)

### 4.1 `sp_add_review`: yorum kaydı ve puan güncellemesini tek transaction'da yürütme
- Yetki, randevu tamamlanma durumu, mükerrer yorum ve puan aralığını kontrol eder; hata durumunda `ROLLBACK` ve `50040`–`50044` üretir.

### 4.2 `trg_update_avg_rating`: sağlayıcı puan senkronizasyonu
- `reviews` ekleme/güncelleme/silme sonrası `providers.avg_rating` ve `review_count` alanlarını günceller.

### 4.3 `fn_avg_rating` ve `vw_top_rated`
- **`fn_avg_rating(@provider_id)`:** Aktif (`is_deleted = 0`) yorum ortalamasını döndürür.
- **`vw_top_rated`:** Ortalama puan ve yorum sayısına göre sağlayıcı sıralama görünümü sunar.

## 5. Örnek sorgular (`sql/queries/nursin_queries.sql`)
- `EXEC dbo.sp_add_review @booking_id = 1, @user_id = 1, @rating = 5, @comment = N'Hizmetten memnun kaldım.';`
- `SELECT dbo.fn_avg_rating(1) AS avg_rating_p1;`
- `SELECT TOP 10 provider_id, business_name, avg_rating, review_count FROM dbo.vw_top_rated ORDER BY avg_rating DESC, review_count DESC;`
- `SELECT p.id, p.business_name, p.avg_rating, p.review_count, dbo.fn_avg_rating(p.id) AS fn_avg FROM dbo.providers AS p ORDER BY p.id;`

## 6. Ekran görüntüsü için sorgular
- **Ekran görüntüsü 1 (`12-yorum-basarili.png`):** Başarılı `sp_add_review` çağrısı ve `providers` puan güncellemesi.
  > ![Başarılı değerlendirme ve puan güncellemesi](img/12-yorum-basarili.png)
- **Ekran görüntüsü 2 (`13-yorum-hatasi.png`):** `sp_add_review` hata kodu (`50040`–`50044`) ve `ROLLBACK` doğrulaması.
  > ![sp_add_review hata ve rollback testi](img/13-yorum-hatasi.png)
- **Ekran görüntüsü 3 (`14-top-rated.png`):** `vw_top_rated` ve `fn_avg_rating` doğrulama çıktısı.
  > ![vw_top_rated ve fn_avg_rating doğrulaması](img/14-top-rated.png)

## 7. Sınırlamalar
- **E-R diyagramı ve README:** `docs/er-diagram.md` eklendi; `README.md` ortak satır güncellemesi ekip onayıyla yapılır.
- **Ek özellik:** Ağırlıklı puan formülü, `RANK()` / `ROW_NUMBER()` ve konum birleşimi faz/ek kapsam olarak değerlendirilir.
- **Ortak rapor birleştirme:** `busra.md`, `ikra.md` ve `nursin.md` final teslimde birleştirilip sunum provası yapılacaktır.
