# Pati İzi — Topluluk, Etkinlik ve Değerlendirme Modülü Raporu (Nurşin)

## 1. Modül Kapsamı
Bu bölüm; **Topluluk**, **Etkinlik** ve **Hizmet Sonrası Değerlendirme** modüllerinin veritabanı tasarımını, ileri düzey T-SQL nesnelerini, örnek veri (seed) kurgusunu ve doğrulama sorgularını kapsar.

- **Tablolar (`sql/04_community.sql`):** `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`
- **İleri düzey nesneler (`sql/06_advanced_nursin.sql`):** `sp_add_review`, `fn_avg_rating`, `trg_update_avg_rating`, `vw_top_rated`
- **Seed verileri (`sql/seed/03_seed_community.sql`):** Topluluk gönderileri, iç içe yorumlar, beğeniler, etkinlikler, katılımlar, değerlendirmeler ve `providers.avg_rating` / `review_count` senkronizasyonu
- **Sorgular (`sql/queries/nursin_queries.sql`):** JOIN özetleri, görünüm ve fonksiyon tutarlılık kontrolü, alt sorgu, `UPDATE` ve `DELETE` örnekleri

## 2. Şema ve İlişkiler
- `posts.user_id` → `users.id`
- `comments.post_id` → `posts.id`, `comments.user_id` → `users.id`, `comments.parent_comment_id` → `comments.id` (yanıt zinciri)
- `likes.user_id` → `users.id`, `likes.post_id` → `posts.id` / `likes.comment_id` → `comments.id`
- `events.organizer_id` → `users.id`
- `event_participants.event_id` → `events.id`, `event_participants.user_id` → `users.id`
- `reviews.booking_id` → `bookings.id` (`UNIQUE`), `reviews.provider_id` → `providers.id`, `reviews.reviewer_id` → `users.id`

## 3. Nesne ve Hata Kodu Sözleşmesi
- **`sp_add_review`:** Yalnızca tamamlanmış ve kullanıcıya ait randevular için tek transaction içinde değerlendirme ekler; `50040`–`50044` aralığında `THROW` hata kodları kullanır.
- **`fn_avg_rating`:** Sağlayıcının silinmemiş (`is_deleted = 0`) yorumlarından ortalama puanı hesaplar.
- **`trg_update_avg_rating`:** `reviews` değişikliklerinde `providers.avg_rating` ve `providers.review_count` alanlarını günceller.
- **`vw_top_rated`:** `providers.business_name`, `avg_rating`, `review_count` ve sıralama bilgisini sunar.

## 4. Doğrulama ve Teslim Notu
- Şema sözleşmesi (`docs/schema-contract.md`) ile uyum için `USE pati_db;`, `business_name` ve `services` üzerinden `provider_id` eşleşmesi güncellenmiştir.
- `api/` klasörü bu depoda bulunmamakta; `frontend/index.html` mevcuttur. `docs/er-diagram` için ekip içi onaylı diyagram dosyası ayrıca eklenecektir.
