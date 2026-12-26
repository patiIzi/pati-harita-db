# Veritabanı Normalizasyon Analizi (`pati_db`)

Bu belge, **Pati İzi (pati-harita-db)** projesinin ilişkisel veritabanı tasarımının **1NF, 2NF ve 3NF (Üçüncü Normal Form)** kurallarına uygunluğunu ve performans/tarihsel doğruluk amacıyla yapılan **bilinçli denormalizasyon** kararlarını açıklamaktadır.

Proje **5 modül ve toplam 23 tablodan** oluşmaktadır:
- **Çekirdek (`01_core.sql`):** `roles`, `users`, `districts`, `addresses`
- **Evcil Hayvan (`02_pets.sql`):** `species`, `breeds`, `pets`, `vaccinations`, `health_records`
- **Bakım ve Rezervasyon (`03_care_booking.sql`):** `providers`, `services`, `availability`, `bookings`
- **Topluluk (`04_community.sql`):** `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`
- **Pazaryeri (`05_shop.sql`):** `product_categories`, `products`, `orders`, `order_items`

---

## 1. Birinci Normal Form (1NF) — Atomik Değerler

**Kural:** Her sütun yalnızca tek bir (atomik) değer içermeli ve tablolarda tekrarlayan sütun grupları (`pet1`, `pet2` veya `gun1`, `gun2` gibi) bulunmamalıdır.

**Projede Uygulanan Örnekler:**
- **`availability`:** Bir sağlayıcının çalışma gün ve saatleri `providers` tablosunda virgülle ayrılmış metin (`"Pzt 09-18, Çar 09-18"`) olarak değil, `availability` tablosunda her gün/saat aralığı için ayrı bir satır hâlinde tutulur.
- **`vaccinations` ve `health_records`:** Bir evcil hayvanın birden fazla aşısı ve veteriner ziyareti, `pets` tablosuna eklenen sütunlarla değil, `pet_id` yabancı anahtarıyla bağlı ayrı tablolarla modellenmiştir.
- **`comments` ve `likes`:** Gönderilere yapılan yorumlar ve beğeniler `posts` tablosunda liste olarak tutulmaz; her yorum ve beğeni ayrı bir satırdır. Ayrıca `comments.parent_comment_id` ile iç içe (yanıt) yorumlar da atomik şekilde saklanır.
- **`order_items`:** Bir siparişteki birden fazla ürün, `orders` içinde `product1, product2` şeklinde değil, ayrı satırlar olarak tutulur.
- **`addresses.location`:** Konum bilgisi `GEOGRAPHY` tipinde tek bir nokta (`POINT`, SRID 4326) olarak atomik biçimde saklanır ve `CHECK` kısıtı ile doğrulanır.

---

## 2. İkinci Normal Form (2NF) — Kısmi Bağımlılıkların Kaldırılması

**Kural:** Tablo 1NF'de olmalı ve anahtar olmayan her sütun, birincil/aday anahtarın tamamına tam fonksiyonel olarak bağlı olmalıdır (kısmi bağımlılık olmamalıdır).

**Projede Uygulanan Örnekler:**
- **Tüm tablolarda tekil vekil anahtar (Surrogate Key):** `id INT IDENTITY(1,1) PRIMARY KEY` yapısı kullanıldığı için anahtar olmayan sütunların bileşik anahtarın bir parçasına bağlı kalması önlenmiştir.
- **Çoka-çok (N:M) ilişki tablolarında veri tekrarı yok:**
  - **`order_items` (`UNIQUE(order_id, product_id)`):** Ürün adı (`name`), kategori veya açıklama bu tabloda tekrarlanmaz; yalnızca o sipariş-ürün eşleşmesine ait `quantity` ve `unit_price` tutulur. Ürün bilgileri `product_id` üzerinden `products` tablosundan alınır.
  - **`event_participants` (`UNIQUE(event_id, user_id)`):** Etkinlik başlığı, tarihi veya katılımcı adı/e-postası tekrarlanmaz; yalnızca katılım durumu (`status`) ve tarihi (`joined_at`) saklanır.
  - **`likes` (`UX_likes_user_post`, `UX_likes_user_comment`):** Yalnızca beğenen kullanıcı ve hedef (`post_id` veya `comment_id`) tutulur; `CHECK` kısıtı ile tek bir hedefe beğeni atılması zorunlu kılınmıştır.

---

## 3. Üçüncü Normal Form (3NF) — Geçişli Bağımlılıkların Kaldırılması

**Kural:** Tablo 2NF'de olmalı ve anahtar olmayan hiçbir sütun, başka bir anahtar olmayan sütuna bağlı olmamalıdır (geçişli bağımlılık / *transitive dependency* olmamalıdır).

**Projede Uygulanan Temel 3NF Ayrıştırmaları:**

| Modül | Ayrıştırılan Tablolar | Önlenen Geçişli Bağımlılık |
| --- | --- | --- |
| Çekirdek | `users` → `roles` | `user_id → role_id → role_name` ayrıştırıldı; rol adı yalnızca `roles` tablosunda tutulur. |
| Çekirdek | `addresses` → `districts` | `address_id → district_id → district_name` ayrıştırıldı; Elazığ'ın 11 ilçe adı tek yerde saklanır. |
| Evcil Hayvan | `pets` → `breeds` → `species` | `pet_id → breed_id → species_id → species_name` bağımlılığı kırıldı. `pets` içinde tür adı tutulmaz, `breeds` üzerinden `species` tablosuna erişilir. |
| Bakım | `services` → `providers` → `addresses` | Hizmetler tablosunda işletme adı, türü veya adresi tekrar edilmez; `provider_id` ile referans verilir. |
| Pazaryeri | `products` → `product_categories` | `product_id → category_id → category_name` bağımlılığı kırıldı; kategori adı yalnızca `product_categories` içinde yer alır. |
| Pazaryeri | `orders` → `addresses` → `users` | `order_id → address_id → user_id` geçişli bağımlılığı kırıldı; `orders.user_id` kaldırılarak müşteri bilgisi teslimat adresi üzerinden bulunur. |
| Topluluk | `events` → `users` | Etkinlik düzenleyicisinin adı ve iletişim bilgileri `events` içinde tekrarlanmaz (`organizer_id`). |

> **Not (`orders.user_id` kaldırılması):** Bir siparişin teslimat adresi (`address_id`) zaten `addresses.user_id` üzerinden bir kullanıcıya bağlıdır. `orders` tablosunda ayrıca `user_id` tutulması `order_id → address_id → user_id` şeklinde geçişli bağımlılığa ve veri çelişkisi riskine (sipariş sahibi ile adres sahibinin farklı girilmesi) yol açacağı için `user_id` sütunu kaldırılarak 3NF uyumluluğu güçlendirilmiştir.

---

## 4. Bilinçli Denormalizasyon ve Tarihsel Doğruluk Kararları

Gerçek dünya performans ihtiyaçları ve finansal/tarihsel tutarlılık gereği bazı alanlar bilinçli olarak saklanmaktadır:

1. **`providers.avg_rating` ve `providers.review_count` (Performans):**
   Normal şartlarda `reviews` tablosu üzerinden `AVG(rating)` ve `COUNT(*)` ile hesaplanabilir. Ancak harita (`sp_find_nearby_places`) ve listeleme sorgularında her istekte büyük bir `JOIN` ve gruplama maliyetinden kaçınmak için `providers` tablosunda saklanır. Tutarlılık, `trg_update_avg_rating` trigger'ı ile otomatik sağlanır.

2. **`bookings.total_price` (Tarihsel Doğruluk):**
   Hizmetin güncel fiyatı `services.price` alanındadır. Ancak ileride bir hizmetin fiyatına zam yapıldığında geçmiş rezervasyonların tutarının değişmemesi için rezervasyon anındaki fiyat `bookings.total_price` alanına kaydedilir.

3. **`order_items.unit_price` (Tarihsel Doğruluk):**
   Aynı şekilde, ürün fiyatı (`products.price`) sonradan güncellense bile eski siparişlerin fatura tutarının korunması için sipariş anındaki birim fiyat `order_items.unit_price` sütununda saklanır.

---

## 5. Anomali Önleme Özeti

| Anomali Türü | Tasarımdaki Çözüm |
| --- | --- |
| **Ekleme Anomalisi** | Bir hayvan türü (`species`), ırk (`breeds`), rol (`roles`), ilçe (`districts`) veya ürün kategorisi (`product_categories`), henüz ona bağlı bir kayıt olmasa bile bağımsız olarak eklenebilir. |
| **Güncelleme Anomalisi** | Bir ilçenin, rolün, türün veya ürünün adı değiştiğinde yalnızca ilgili ana tablodaki **tek bir satır** güncellenir; tüm bağlı kayıtlar yabancı anahtar üzerinden otomatik güncel bilgiyi gösterir. |
| **Silme Anomalisi** | Bir rezervasyon veya sipariş silinse bile müşteri (`users`), hizmet (`services`) veya ürün (`products`) bilgileri kaybolmaz. Ayrıca ana kayıtlarda fiziksel silme yerine **`is_deleted = 1` (soft delete)** uygulanarak veri geçmişi korunur. |