# Ortak Şema Sözleşmesi

> **Taslak.** ER toplantısında üç üyenin onayıyla kesinleşir. Kesinleştikten sonra bir ismi değiştirmek için ekipte onay alınır ve bu belge önce güncellenir. Belge ile kod arasında çelişki olursa belge esas alınır.

## 1. İsimlendirme

| Konu | Kural |
| --- | --- |
| Dil ve biçim | İngilizce, `snake_case` |
| Tablo adı | Çoğul (`users`, `health_records`) |
| Birincil anahtar | `id` |
| Yabancı anahtar | `<tablo_tekil>_id` (`user_id`, `pet_id`) |
| Zaman damgaları | `created_at`, `updated_at` |
| Silme | `is_deleted` (soft delete) |
| Nesne önekleri | `sp_`, `fn_`, `trg_`, `vw_`, `ix_` |

## 2. Veri tipleri

| Kullanım | Tip |
| --- | --- |
| Birincil anahtar | `INT IDENTITY(1,1)` |
| Metin | `NVARCHAR(n)` (Türkçe karakterler için) |
| Tarih ve saat | `DATETIME2` |
| Para | `DECIMAL(10,2)` |
| Evet/hayır | `BIT` |
| Durum alanları | `NVARCHAR` + `CHECK` kısıtı (örn. `payment_status`) |
| Konum | `GEOGRAPHY`, SRID 4326, `geography::Point(enlem, boylam, 4326)` |

Veritabanı `COLLATE Turkish_CI_AS` ile oluşturulur.

## 3. Silme kuralları (varsayılan)

- Ana kayıtlar (`users`, `pets`, `providers`, `products`): fiziksel silinmez, `is_deleted = 1` yapılır
- Bağlı detay kayıtları (`order_items`, `event_participants`, `likes`): üst kaydı silinince `ON DELETE CASCADE`
- Diğer yabancı anahtarlar: `ON DELETE NO ACTION`

## 4. Modüller arası ortak noktalar

| Ortak nokta | Sahibi | Kullananlar |
| --- | --- | --- |
| `users.id` | Büşra | Herkes |
| `addresses.location` (`GEOGRAPHY`) | Büşra | `providers` (İkra), `sp_find_nearby_places` (Büşra) |
| `providers.avg_rating`, `providers.review_count` | İkra (sütun) | `trg_update_avg_rating` (Nurşin) günceller |
| `bookings.id` | İkra | `reviews.booking_id` (Nurşin, `UNIQUE`) |
| `bookings.status` | İkra | `reviews` yalnızca `completed` durumundaki rezervasyona eklenir |

## 5. Tablo ve sütun ayrıntıları

Her üye kendi modülünün tablolarını ER toplantısından sonra buraya ekler (sütun adı, tip, null olup olmadığı, kısıtlar).

### Büşra: `roles`, `users`, `districts`, `addresses`, `product_categories`, `products`, `orders`, `order_items`
_(doldurulacak)_

### İkra: `species`, `breeds`, `pets`, `vaccinations`, `health_records`, `providers`, `services`, `availability`, `bookings`
_(doldurulacak)_

### Nurşin: `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`
_(doldurulacak)_
