# Ortak Şema Sözleşmesi

> **Taslak.** ER toplantısında üç üyenin onayıyla kesinleşir. Kesinleştikten sonra bir ismi değiştirmek için ekipte onay alınır ve bu belge önce güncellenir. Belge ile kod arasında çelişki olursa belge esas alınır.

## 1. İsimlendirme

| Konu | Kural |
| --- | --- |
| Dil ve biçim | İngilizce, `snake_case` |
| Tablo adı | Çoğul (`users`, `health_records`) |
| Birincil anahtar | `id` |
| Yabancı anahtar | `<tablo_tekil>_id` (`user_id`, `pet_id`) |
| Zaman damgaları | `created_at`, `updated_at`: `DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()`. Her `UPDATE` işleminde `updated_at` ayrıca güncellenir |
| Silme | `is_deleted` (soft delete) |
| Nesne önekleri | `sp_`, `fn_`, `trg_`, `vw_`, `ix_` |

## 2. Veri tipleri

| Kullanım | Tip |
| --- | --- |
| Birincil anahtar | `INT IDENTITY(1,1)` |
| Metin | `NVARCHAR(n)` (Türkçe karakterler için) |
| Tarih ve saat | `DATETIME2(0)` (yalnızca gün gerekiyorsa `DATE`, yalnızca saat gerekiyorsa `TIME(0)`) |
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

Ortak tablolar (`sql/01_core.sql`, hazır). Diğer modüller bunlara bağlanır:

**`roles`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `name` | `NVARCHAR(30)` | `UNIQUE`. Değerler: `owner`, `caregiver`, `veterinarian`, `admin` |
| `description` | `NVARCHAR(100)` | null olabilir |

**`users`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `role_id` | `INT` | FK → `roles.id` |
| `full_name` | `NVARCHAR(100)` | zorunlu |
| `email` | `NVARCHAR(150)` | `UNIQUE`, biçim `CHECK` ile doğrulanır |
| `password_hash` | `NVARCHAR(255)` | zorunlu, parola düz saklanmaz |
| `phone` | `NVARCHAR(20)` | null olabilir, yalnızca rakam, `+` ve boşluk |
| `is_deleted` | `BIT` | varsayılan 0 |
| `created_at`, `updated_at` | `DATETIME2(0)` | varsayılan `SYSDATETIME()` |

**`districts`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `name` | `NVARCHAR(50)` | `UNIQUE`, Elazığ'ın 11 ilçesi |

**`addresses`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `user_id` | `INT` | FK → `users.id` |
| `district_id` | `INT` | FK → `districts.id` |
| `title` | `NVARCHAR(50)` | null olabilir (Ev, İş yeri, Klinik) |
| `address_line` | `NVARCHAR(250)` | zorunlu |
| `location` | `GEOGRAPHY` | zorunlu. `CHECK`: nokta, SRID 4326, Elazığ'ı kapsayan kaba dikdörtgen içinde |
| `is_deleted` | `BIT` | varsayılan 0 |
| `created_at`, `updated_at` | `DATETIME2(0)` | varsayılan `SYSDATETIME()` |

Mağaza tabloları (`sql/05_shop.sql`, hazır):

**`product_categories`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `name` | `NVARCHAR(60)` | `UNIQUE` |

**`products`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `category_id` | `INT` | FK → `product_categories.id` |
| `name` | `NVARCHAR(100)` | `UNIQUE` |
| `description` | `NVARCHAR(300)` | null olabilir |
| `price` | `DECIMAL(10,2)` | `CHECK (price > 0)` |
| `stock` | `INT` | varsayılan 0, `CHECK (stock >= 0)` |
| `is_deleted`, `created_at`, `updated_at` | — | genel kurallar |

**`orders`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `user_id` | `INT` | FK → `users.id` |
| `address_id` | `INT` | FK → `addresses.id` (teslimat adresi) |
| `status` | `NVARCHAR(20)` | `pending`, `confirmed`, `shipped`, `delivered`, `cancelled` |
| `payment_status` | `NVARCHAR(20)` | `unpaid`, `paid`, `refunded` |
| `order_date` | `DATETIME2(0)` | varsayılan `SYSDATETIME()` |
| `created_at`, `updated_at` | `DATETIME2(0)` | varsayılan `SYSDATETIME()` |

Sipariş toplamı saklanmaz, `fn_order_total` ile kalemlerden hesaplanır.

**`order_items`**

| Sütun | Tip | Kural |
| --- | --- | --- |
| `id` | `INT IDENTITY` | PK |
| `order_id` | `INT` | FK → `orders.id`, `ON DELETE CASCADE` |
| `product_id` | `INT` | FK → `products.id` |
| `quantity` | `INT` | `CHECK (quantity > 0)` |
| `unit_price` | `DECIMAL(10,2)` | sipariş anındaki fiyat, `CHECK (unit_price > 0)` |
| — | — | `UNIQUE (order_id, product_id)` |

### İkra: `species`, `breeds`, `pets`, `vaccinations`, `health_records`, `providers`, `services`, `availability`, `bookings`
#### `species` (`sql/02_pets.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `name` NVARCHAR(50) NOT NULL UNIQUE

#### `breeds` (`sql/02_pets.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `species_id` INT NOT NULL FOREIGN KEY REFERENCES species(id) ON DELETE NO ACTION
- `name` NVARCHAR(100) NOT NULL

#### `pets` (`sql/02_pets.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `owner_id` INT NOT NULL FOREIGN KEY REFERENCES users(id) ON DELETE NO ACTION
- `breed_id` INT NOT NULL FOREIGN KEY REFERENCES breeds(id) ON DELETE NO ACTION
- `name` NVARCHAR(100) NOT NULL
- `birth_date` DATE NULL
- `gender` NVARCHAR(10) CHECK (gender IN ('male', 'female', 'unknown'))
- `weight_kg` DECIMAL(5,2) NULL
- `is_neutered` BIT NOT NULL DEFAULT 0
- `notes` NVARCHAR(500) NULL
- `is_deleted` BIT NOT NULL DEFAULT 0
- `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
- `updated_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

#### `vaccinations` (`sql/02_pets.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `pet_id` INT NOT NULL FOREIGN KEY REFERENCES pets(id) ON DELETE NO ACTION
- `vaccine_name` NVARCHAR(100) NOT NULL
- `administered_date` DATE NOT NULL
- `next_due_date` DATE NULL
- `vet_name` NVARCHAR(100) NULL
- `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()


#### `health_records` (`sql/02_pets.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `pet_id` INT NOT NULL FOREIGN KEY REFERENCES pets(id) ON DELETE NO ACTION
- `visit_date` DATE NOT NULL
- `diagnosis` NVARCHAR(250) NOT NULL
- `treatment` NVARCHAR(500) NULL
- `notes` NVARCHAR(500) NULL
- `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

#### `providers` (`sql/03_care_booking.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `user_id` INT NOT NULL UNIQUE FOREIGN KEY REFERENCES users(id) ON DELETE NO ACTION
- `address_id` INT NOT NULL FOREIGN KEY REFERENCES addresses(id) ON DELETE NO ACTION
- `business_name` NVARCHAR(150) NOT NULL
- `provider_type` NVARCHAR(20) CHECK (provider_type IN ('sitter', 'vet', 'clinic'))
- `bio` NVARCHAR(500) NULL
- `avg_rating` DECIMAL(3,2) NOT NULL DEFAULT 0.00
- `review_count` INT NOT NULL DEFAULT 0
- `is_deleted` BIT NOT NULL DEFAULT 0
- `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
- `updated_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

#### `services` (`sql/03_care_booking.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `provider_id` INT NOT NULL FOREIGN KEY REFERENCES providers(id) ON DELETE NO ACTION
- `title` NVARCHAR(100) NOT NULL
- `description` NVARCHAR(500) NULL
- `price` DECIMAL(10,2) NOT NULL
- `duration_minutes` INT NOT NULL
- `is_active` BIT NOT NULL DEFAULT 1
- `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

#### `availability` (`sql/03_care_booking.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `provider_id` INT NOT NULL FOREIGN KEY REFERENCES providers(id) ON DELETE NO ACTION
- `day_of_week` TINYINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7)
- `start_time` TIME(0) NOT NULL
- `end_time` TIME(0) NOT NULL
- `is_available` BIT NOT NULL DEFAULT 1

#### `bookings` (`sql/03_care_booking.sql`)
- `id` INT IDENTITY(1,1) PRIMARY KEY
- `user_id` INT NOT NULL FOREIGN KEY REFERENCES users(id) ON DELETE NO ACTION
- `pet_id` INT NOT NULL FOREIGN KEY REFERENCES pets(id) ON DELETE NO ACTION
- `service_id` INT NOT NULL FOREIGN KEY REFERENCES services(id) ON DELETE NO ACTION
- `start_time` DATETIME2(0) NOT NULL
- `end_time` DATETIME2(0) NOT NULL
- `total_price` DECIMAL(10,2) NOT NULL
- `status` NVARCHAR(20) NOT NULL CHECK (status IN ('pending', 'confirmed', 'completed', 'cancelled'))
- `payment_status` NVARCHAR(20) NOT NULL CHECK (payment_status IN ('unpaid', 'paid', 'refunded'))
- `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
- `updated_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

### Nurşin: `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`
 ### Nurşin: `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`

- **`posts`**: Topluluk gönderileri
  - `post_id` INT IDENTITY(1,1) PK
  - `user_id` INT NOT NULL FK (`users.user_id`)
  - `title` NVARCHAR(150) NOT NULL
  - `content` NVARCHAR(MAX) NOT NULL
  - `image_url` NVARCHAR(255) NULL
  - `post_type` NVARCHAR(30) NOT NULL DEFAULT 'general'
  - `like_count` INT NOT NULL DEFAULT 0
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `updated_at` DATETIME2(0) NULL

- **`comments`**: Gönderi yorumları
  - `comment_id` INT IDENTITY(1,1) PK
  - `post_id` INT NOT NULL FK (`posts.post_id`)
  - `user_id` INT NOT NULL FK (`users.user_id`)
  - `content` NVARCHAR(1000) NOT NULL
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

- **`likes`**: Gönderi beğenileri
  - `like_id` INT IDENTITY(1,1) PK
  - `post_id` INT NOT NULL FK (`posts.post_id`)
  - `user_id` INT NOT NULL FK (`users.user_id`)
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `UQ (post_id, user_id)`

- **`events`**: Topluluk etkinlikleri
  - `event_id` INT IDENTITY(1,1) PK
  - `organizer_id` INT NOT NULL FK (`users.user_id`)
  - `title` NVARCHAR(150) NOT NULL
  - `description` NVARCHAR(MAX) NULL
  - `location` NVARCHAR(255) NOT NULL
  - `event_date` DATETIME2(0) NOT NULL
  - `capacity` INT NULL
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

- **`event_participants`**: Etkinlik katılımcıları
  - `participant_id` INT IDENTITY(1,1) PK
  - `event_id` INT NOT NULL FK (`events.event_id`)
  - `user_id` INT NOT NULL FK (`users.user_id`)
  - `status` NVARCHAR(20) NOT NULL DEFAULT 'joined'
  - `joined_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `UQ (event_id, user_id)`

- **`reviews`**: Hizmet/rezervasyon değerlendirmeleri
  - `review_id` INT IDENTITY(1,1) PK
  - `booking_id` INT NOT NULL FK (`bookings.booking_id`)
  - `reviewer_id` INT NOT NULL FK (`users.user_id`)
  - `provider_id` INT NOT NULL FK (`users.user_id`)
  - `rating` TINYINT NOT NULL CHECK (rating BETWEEN 1 AND 5)
  - `comment` NVARCHAR(1000) NULL
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
### Nurşin: `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews`

- **`posts`**: Topluluk gönderileri
  - `id` INT IDENTITY(1,1) PK
  - `user_id` INT NOT NULL FK (`users.id`)
  - `title` NVARCHAR(150) NULL
  - `body` NVARCHAR(MAX) NOT NULL
  - `post_type` NVARCHAR(20) NOT NULL DEFAULT 'general'
  - `is_deleted` BIT NOT NULL DEFAULT 0
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `updated_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

- **`comments`**: Gönderi yorumları ve iç içe yanıtlar
  - `id` INT IDENTITY(1,1) PK
  - `post_id` INT NOT NULL FK (`posts.id`)
  - `user_id` INT NOT NULL FK (`users.id`)
  - `parent_comment_id` INT NULL FK (`comments.id`)
  - `body` NVARCHAR(1000) NOT NULL
  - `is_deleted` BIT NOT NULL DEFAULT 0
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `updated_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

- **`likes`**: Gönderi ve yorum beğenileri
  - `id` INT IDENTITY(1,1) PK
  - `user_id` INT NOT NULL FK (`users.id`)
  - `post_id` INT NULL FK (`posts.id`)
  - `comment_id` INT NULL FK (`comments.id`)
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `CHECK` (`CK_likes_target`: `post_id` ve `comment_id` sütunlarından tam olarak biri dolu)
  - Filtreli `UNIQUE` indeksler: `(user_id, post_id)` ve `(user_id, comment_id)`

- **`events`**: Topluluk etkinlikleri
  - `id` INT IDENTITY(1,1) PK
  - `organizer_id` INT NOT NULL FK (`users.id`)
  - `title` NVARCHAR(150) NOT NULL
  - `description` NVARCHAR(1000) NULL
  - `location_text` NVARCHAR(200) NOT NULL
  - `event_start` DATETIME2(0) NOT NULL
  - `event_end` DATETIME2(0) NULL
  - `status` NVARCHAR(20) NOT NULL DEFAULT 'upcoming'
  - `is_deleted` BIT NOT NULL DEFAULT 0
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `updated_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()

- **`event_participants`**: Etkinlik katılımcıları
  - `id` INT IDENTITY(1,1) PK
  - `event_id` INT NOT NULL FK (`events.id`)
  - `user_id` INT NOT NULL FK (`users.id`)
  - `status` NVARCHAR(20) NOT NULL DEFAULT 'going'
  - `joined_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `UQ (event_id, user_id)`

- **`reviews`**: Hizmet/rezervasyon değerlendirmeleri
  - `id` INT IDENTITY(1,1) PK
  - `booking_id` INT NOT NULL FK (`bookings.id`)
  - `provider_id` INT NOT NULL FK (`providers.id`)
  - `reviewer_id` INT NOT NULL FK (`users.id`)
  - `rating` TINYINT NOT NULL CHECK (rating BETWEEN 1 AND 5)
  - `comment` NVARCHAR(1000) NULL
  - `is_deleted` BIT NOT NULL DEFAULT 0
  - `created_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `updated_at` DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
  - `UQ (booking_id)`
