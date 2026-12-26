# Rapor Bölümü: Nurşin

## 1. Kapsam
Topluluk, etkinlik ve hizmet sonrası değerlendirme modüllerinin şema tasarımı, ileri düzey T-SQL nesneleri, örnek veri yüklemesi ve doğrulama sorguları.
- Tablolar (`sql/04_community.sql`): `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`
- Nesneler (`sql/06_advanced_nursin.sql`): `sp_add_review`, `fn_avg_rating`, `trg_update_avg_rating`, `vw_top_rated`
- Seed ve sorgular: `sql/seed/03_seed_community.sql`, `sql/queries/nursin_queries.sql`

## 2. Şema ve tasarım kararları
- `comments.parent_comment_id` öz-ilişkisiyle yanıt zinciri desteklenir.
- `reviews.booking_id` üzerindeki `UNIQUE` kısıtı tek randevuya tek değerlendirme kuralını uygular.
- `docs/schema-contract.md` ile uyum için `USE pati_db;`, `business_name` ve `services` üzerinden `provider_id` eşleşmesi esas alınmıştır.

## 3. Kısıtlar ve bağımlılıklar
- `providers.avg_rating` ve `providers.review_count` İkra'nın tablosunda yer alır; `trg_update_avg_rating` ile güncellenir.
- `reviews.booking_id` → `bookings.id`, `posts.user_id` → `users.id`, `events.organizer_id` → `users.id`.

## 4. Transaction, function, trigger ve view (`06_advanced_nursin.sql`)
- `sp_add_review`: Tamamlanmış ve ilgili kullanıcıya ait randevularda tek transaction içinde kayıt açar; `50040`–`50044` aralığında `THROW` hata kodları üretir.
- `fn_avg_rating`: Silinmemiş (`is_deleted = 0`) değerlendirmelerden ortalama puanı hesaplar.
- `trg_update_avg_rating`: Ekleme/güncelleme/silme sonrası sağlayıcı puan ve adet alanlarını senkronize eder.
- `vw_top_rated`: `providers.business_name`, `avg_rating`, `review_count` ve sıralama bilgisini sunar.

## 5. Örnek sorgular ve doğrulama
- `sql/queries/nursin_queries.sql` içinde JOIN özetleri, görünüm ve fonksiyon tutarlılık kontrolü, alt sorgu, `UPDATE` ve `DELETE` akışları yer alır.

## 6. Ekran görüntüsü için sorgular
- `SELECT TOP 10 * FROM vw_top_rated;`
- `SELECT provider_id, dbo.fn_avg_rating(provider_id) AS avg_rating FROM providers;`

## 7. Sınırlamalar ve teslim notları
- `docs/er-diagram.md` içinde 5 modül / 23 tablo için Mermaid taslağı eklendi; nihai görsel/ortak tablo güncellemesi ekip onayıyla yapılır.
- Depoda `api/` klasörü bulunmamaktadır; `frontend/index.html` mevcuttur.
