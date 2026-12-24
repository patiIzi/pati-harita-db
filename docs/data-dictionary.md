# Veri Sözlüğü (`pati_db`)

Bu belge, **Pati İzi (pati-harita-db)** veritabanında yer alan **5 modül ve 23 tablonun** sütunlarını, veri tiplerini, boş geçilebilirlik durumlarını, varsayılan değerlerini, kısıtlarını ve açıklamalarını içerir.

- **Veritabanı / Sıralama:** `pati_db` (`Turkish_CI_AS`)
- **Tarih Standardı:** `DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()`
- **Silme Politikası:** Ana kayıtlarda fiziksel silme yerine `is_deleted = 1` (soft delete) uygulanır.

---

## 1. Çekirdek Modülü (`sql/01_core.sql`) — Sorumlu: Büşra

### 1.1. `roles`
Sistemdeki kullanıcı rollerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_roles`) | Rol birincil anahtarı |
| `name` | `NVARCHAR(30)` | Hayır | — | UNIQUE (`uq_roles_name`) | Rol adı |
| `description` | `NVARCHAR(100)` | Evet | — | — | Rol açıklaması |

### 1.2. `users`
Kayıtlı kullanıcı hesaplarını tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_users`) | Kullanıcı birincil anahtarı |
| `role_id` | `INT` | Hayır | — | FK → `roles(id)` (`fk_users_role`) | Kullanıcının rolü |
| `full_name` | `NVARCHAR(100)` | Hayır | — | — | Ad soyad |
| `email` | `NVARCHAR(150)` | Hayır | — | UNIQUE (`uq_users_email`), CHECK (`email LIKE '%_@_%._%'`) | E-posta adresi |
| `password_hash` | `NVARCHAR(255)` | Hayır | — | — | Özetlenmiş (hash) parola |
| `phone` | `NVARCHAR(20)` | Evet | — | CHECK (yalnızca `0-9`, `+` ve boşluk) | Telefon numarası |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

- **İndeks:** `ix_users_role_id (role_id)`

### 1.3. `districts`
Elazığ'ın 11 ilçesini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_districts`) | İlçe birincil anahtarı |
| `name` | `NVARCHAR(50)` | Hayır | — | UNIQUE (`uq_districts_name`) | İlçe adı |

### 1.4. `addresses`
Kullanıcılara ve hizmet sağlayıcılara ait coğrafi adres kayıtlarını tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_addresses`) | Adres birincil anahtarı |
| `user_id` | `INT` | Hayır | — | FK → `users(id)` (`fk_addresses_user`) | Adresin sahibi |
| `district_id` | `INT` | Hayır | — | FK → `districts(id)` (`fk_addresses_district`) | Bulunduğu ilçe |
| `title` | `NVARCHAR(50)` | Evet | — | — | Adres başlığı (örn. Ev, İş yeri) |
| `address_line` | `NVARCHAR(250)` | Hayır | — | — | Açık adres metni |
| `location` | `GEOGRAPHY` | Hayır | — | CHECK (`STSrid = 4326`, `STGeometryType() = 'Point'`, `Lat BETWEEN 38.2 AND 39.2`, `Long BETWEEN 38.4 AND 40.4`) | Coğrafi nokta konumu |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

- **İndeksler:** `ix_addresses_user_id (user_id)`, `ix_addresses_district_id (district_id)` *(Spatial index benchmark için `06_advanced_busra.sql` içinde eklenir)*

---

## 2. Evcil Hayvan Modülü (`sql/02_pets.sql`) — Sorumlu: İkra

### 2.1. `species`
Hayvan türlerini tutar (Kedi, Köpek, Kuş vb.).

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_species`) | Tür birincil anahtarı |
| `name` | `NVARCHAR(50)` | Hayır | — | UNIQUE (`uq_species_name`) | Tür adı |

### 2.2. `breeds`
Türlere bağlı ırk bilgilerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_breeds`) | Irk birincil anahtarı |
| `species_id` | `INT` | Hayır | — | FK → `species(id)` (`fk_breeds_species`), UNIQUE (`species_id, name`) | Bağlı olduğu tür |
| `name` | `NVARCHAR(100)` | Hayır | — | UNIQUE (`species_id, name`) | Irk adı |

- **İndeks:** `ix_breeds_species_id (species_id)`

### 2.3. `pets`
Kullanıcıların evcil hayvan profillerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_pets`) | Evcil hayvan birincil anahtarı |
| `owner_id` | `INT` | Hayır | — | FK → `users(id)` (`fk_pets_owner`) | Hayvan sahibi |
| `breed_id` | `INT` | Hayır | — | FK → `breeds(id)` (`fk_pets_breed`) | Hayvanın ırkı |
| `name` | `NVARCHAR(100)` | Hayır | — | — | Hayvanın adı |
| `birth_date` | `DATE` | Evet | — | — | Doğum tarihi |
| `gender` | `NVARCHAR(10)` | Hayır | `N'unknown'` | CHECK (`IN (N'male', N'female', N'unknown')`) | Cinsiyet |
| `weight_kg` | `DECIMAL(5,2)` | Evet | — | CHECK (`weight_kg IS NULL OR weight_kg > 0`) | Ağırlık (kg) |
| `is_neutered` | `BIT` | Hayır | `0` | — | Kısırlaştırılmış mı? |
| `notes` | `NVARCHAR(500)` | Evet | — | — | Genel notlar |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

- **İndeksler:** `ix_pets_owner_id (owner_id)`, `ix_pets_breed_id (breed_id)`

### 2.4. `vaccinations`
Evcil hayvanların aşı geçmişini ve sonraki aşı tarihlerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_vaccinations`) | Aşı kaydı birincil anahtarı |
| `pet_id` | `INT` | Hayır | — | FK → `pets(id)` (`fk_vaccinations_pet`) | İlgili evcil hayvan |
| `vaccine_name` | `NVARCHAR(100)` | Hayır | — | — | Aşı adı |
| `administered_date` | `DATETIME2(0)` | Hayır | — | — | Yapıldığı tarih |
| `next_due_date` | `DATETIME2(0)` | Evet | — | CHECK (`next_due_date IS NULL OR next_due_date >= administered_date`) | Bir sonraki aşı tarihi |
| `vet_name` | `NVARCHAR(100)` | Evet | — | — | Aşıyı yapan veteriner adı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |

- **İndeks:** `ix_vaccinations_pet_id (pet_id)`

### 2.5. `health_records`
Evcil hayvanların muayene ve tedavi geçmişini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_health_records`) | Sağlık kaydı birincil anahtarı |
| `pet_id` | `INT` | Hayır | — | FK → `pets(id)` (`fk_health_records_pet`) | İlgili evcil hayvan |
| `visit_date` | `DATETIME2(0)` | Hayır | — | — | Ziyaret tarihi |
| `diagnosis` | `NVARCHAR(250)` | Hayır | — | — | Teşhis |
| `treatment` | `NVARCHAR(500)` | Evet | — | — | Uygulanan tedavi |
| `notes` | `NVARCHAR(500)` | Evet | — | — | Ek notlar |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |

- **İndeks:** `ix_health_records_pet_id (pet_id)`

---

## 3. Bakım Hizmeti ve Rezervasyon Modülü (`sql/03_care_booking.sql`) — Sorumlu: İkra

### 3.1. `providers`
Bakıcı, veteriner ve klinik profillerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_providers`) | Sağlayıcı birincil anahtarı |
| `user_id` | `INT` | Hayır | — | UNIQUE (`uq_providers_user`), FK → `users(id)` (`fk_providers_user`) | Bağlı kullanıcı hesabı |
| `address_id` | `INT` | Hayır | — | FK → `addresses(id)` (`fk_providers_address`) | Hizmet verilen konum |
| `business_name` | `NVARCHAR(150)` | Hayır | — | — | İşletme / profil adı |
| `provider_type` | `NVARCHAR(20)` | Hayır | — | CHECK (`IN (N'sitter', N'vet', N'clinic')`) | Sağlayıcı türü |
| `bio` | `NVARCHAR(500)` | Evet | — | — | Tanıtım yazısı |
| `avg_rating` | `DECIMAL(3,2)` | Hayır | `0.00` | CHECK (`BETWEEN 0.00 AND 5.00`) | Ortalama puan (`trg_update_avg_rating` ile güncellenir) |
| `review_count` | `INT` | Hayır | `0` | CHECK (`review_count >= 0`) | Değerlendirme sayısı (`trg_update_avg_rating` ile güncellenir) |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

- **İndeks:** `ix_providers_address_id (address_id)`

### 3.2. `services`
Sağlayıcıların sunduğu hizmetleri ve fiyatlarını tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_services`) | Hizmet birincil anahtarı |
| `provider_id` | `INT` | Hayır | — | FK → `providers(id)` (`fk_services_provider`) | Hizmeti sunan sağlayıcı |
| `title` | `NVARCHAR(100)` | Hayır | — | — | Hizmet başlığı |
| `description` | `NVARCHAR(500)` | Evet | — | — | Hizmet açıklaması |
| `price` | `DECIMAL(10,2)` | Hayır | — | CHECK (`price > 0`) | Güncel hizmet ücreti |
| `duration_minutes` | `INT` | Hayır | — | CHECK (`duration_minutes > 0`) | Süre (dakika) |
| `is_active` | `BIT` | Hayır | `1` | — | Hizmet aktif mi? |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |

- **İndeks:** `ix_services_provider_id (provider_id)`

### 3.3. `availability`
Sağlayıcıların haftalık müsaitlik aralıklarını tutar (`1` = Pazartesi .. `7` = Pazar).

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_availability`) | Müsaitlik birincil anahtarı |
| `provider_id` | `INT` | Hayır | — | FK → `providers(id)` (`fk_availability_provider`) | İlgili sağlayıcı |
| `day_of_week` | `TINYINT` | Hayır | — | CHECK (`BETWEEN 1 AND 7`) | Haftanın günü |
| `start_time` | `TIME(0)` | Hayır | — | — | Başlangıç saati |
| `end_time` | `TIME(0)` | Hayır | — | CHECK (`end_time > start_time`) | Bitiş saati |
| `is_available` | `BIT` | Hayır | `1` | — | Müsait mi? |

- **İndeks:** `ix_availability_provider_id (provider_id)`

### 3.4. `bookings`
Evcil hayvan sahipleri tarafından oluşturulan hizmet rezervasyonlarını tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_bookings`) | Rezervasyon birincil anahtarı |
| `user_id` | `INT` | Hayır | — | FK → `users(id)` (`fk_bookings_user`) | Rezervasyonu yapan kullanıcı |
| `pet_id` | `INT` | Hayır | — | FK → `pets(id)` (`fk_bookings_pet`) | Hizmet alacak evcil hayvan |
| `service_id` | `INT` | Hayır | — | FK → `services(id)` (`fk_bookings_service`) | Seçilen hizmet |
| `start_time` | `DATETIME2(0)` | Hayır | — | — | Rezervasyon başlangıcı |
| `end_time` | `DATETIME2(0)` | Hayır | — | CHECK (`end_time > start_time`) | Rezervasyon bitişi |
| `total_price` | `DECIMAL(10,2)` | Hayır | — | CHECK (`total_price >= 0`) | Rezervasyon anındaki toplam ücret |
| `status` | `NVARCHAR(20)` | Hayır | `N'pending'` | CHECK (`IN (N'pending', N'confirmed', N'completed', N'cancelled')`) | Rezervasyon durumu |
| `payment_status` | `NVARCHAR(20)` | Hayır | `N'unpaid'` | CHECK (`IN (N'unpaid', N'paid', N'refunded')`) | Ödeme durumu |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

- **İndeksler:** `ix_bookings_user_id (user_id)`, `ix_bookings_pet_id (pet_id)`, `ix_bookings_service_id (service_id)`

---

## 4. Topluluk, Etkileşim ve Değerlendirme Modülü (`sql/04_community.sql`) — Sorumlu: Nurşin

### 4.1. `posts`
Topluluk gönderilerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`PK_posts`) | Gönderi birincil anahtarı |
| `user_id` | `INT` | Hayır | — | FK → `users(id)` (`FK_posts_users`, NO ACTION) | Gönderiyi paylaşan kullanıcı |
| `title` | `NVARCHAR(150)` | Evet | — | — | Gönderi başlığı |
| `body` | `NVARCHAR(MAX)` | Hayır | — | — | Gönderi içeriği |
| `post_type` | `NVARCHAR(20)` | Hayır | `N'general'` | CHECK (`IN (N'general', N'lost_pet', N'found_pet', N'adoption', N'tip')`) | Gönderi türü |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

### 4.2. `comments`
Gönderilere yapılan yorumları ve iç içe yanıtları tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`PK_comments`) | Yorum birincil anahtarı |
| `post_id` | `INT` | Hayır | — | FK → `posts(id)` (`FK_comments_posts`, NO ACTION) | Yorumun ait olduğu gönderi |
| `user_id` | `INT` | Hayır | — | FK → `users(id)` (`FK_comments_users`, NO ACTION) | Yorumu yazan kullanıcı |
| `parent_comment_id` | `INT` | Evet | — | FK → `comments(id)` (`FK_comments_parent`, NO ACTION) | Yanıt verilen üst yorum |
| `body` | `NVARCHAR(1000)` | Hayır | — | — | Yorum metni |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

### 4.3. `likes`
Gönderi veya yorum beğenilerini tutar (tek bir hedef zorunludur).

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`PK_likes`) | Beğeni birincil anahtarı |
| `user_id` | `INT` | Hayır | — | FK → `users(id)` (`FK_likes_users`, NO ACTION) | Beğenen kullanıcı |
| `post_id` | `INT` | Evet | — | FK → `posts(id)` (`FK_likes_posts`, CASCADE) | Beğenilen gönderi |
| `comment_id` | `INT` | Evet | — | FK → `comments(id)` (`FK_likes_comments`, NO ACTION) | Beğenilen yorum |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |

- **Tablo Kısıtı:** `CK_likes_target` — `post_id` ve `comment_id` sütunlarından tam olarak biri dolu olmalıdır.
- **Benzersiz İndeksler:** `UX_likes_user_post (user_id, post_id) WHERE post_id IS NOT NULL`, `UX_likes_user_comment (user_id, comment_id) WHERE comment_id IS NOT NULL`

### 4.4. `events`
Topluluk etkinliklerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`PK_events`) | Etkinlik birincil anahtarı |
| `organizer_id` | `INT` | Hayır | — | FK → `users(id)` (`FK_events_users`, NO ACTION) | Düzenleyen kullanıcı |
| `title` | `NVARCHAR(150)` | Hayır | — | — | Etkinlik başlığı |
| `description` | `NVARCHAR(1000)` | Evet | — | — | Etkinlik açıklaması |
| `location_text` | `NVARCHAR(200)` | Hayır | — | — | Etkinlik konumu |
| `event_start` | `DATETIME2(0)` | Hayır | — | — | Başlangıç tarihi/saati |
| `event_end` | `DATETIME2(0)` | Evet | — | CHECK (`event_end IS NULL OR event_end >= event_start`) | Bitiş tarihi/saati |
| `status` | `NVARCHAR(20)` | Hayır | `N'upcoming'` | CHECK (`IN (N'upcoming', N'ongoing', N'completed', N'cancelled')`) | Etkinlik durumu |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

### 4.5. `event_participants`
Etkinliklere katılan kullanıcıları tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`PK_event_participants`) | Katılım birincil anahtarı |
| `event_id` | `INT` | Hayır | — | FK → `events(id)` (`FK_event_participants_events`, CASCADE), UNIQUE (`event_id, user_id`) | İlgili etkinlik |
| `user_id` | `INT` | Hayır | — | FK → `users(id)` (`FK_event_participants_users`, NO ACTION), UNIQUE (`event_id, user_id`) | Katılan kullanıcı |
| `status` | `NVARCHAR(20)` | Hayır | `N'going'` | CHECK (`IN (N'going', N'interested', N'cancelled')`) | Katılım durumu |
| `joined_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Katılım zamanı |

### 4.6. `reviews`
Yalnızca tamamlanmış (`completed`) rezervasyonlar için yapılan değerlendirmeleri tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`PK_reviews`) | Değerlendirme birincil anahtarı |
| `booking_id` | `INT` | Hayır | — | UNIQUE (`UQ_reviews_booking`), FK → `bookings(id)` (`FK_reviews_bookings`, NO ACTION) | İlgili rezervasyon |
| `provider_id` | `INT` | Hayır | — | FK → `providers(id)` (`FK_reviews_providers`, NO ACTION) | Değerlendirilen sağlayıcı |
| `reviewer_id` | `INT` | Hayır | — | FK → `users(id)` (`FK_reviews_users`, NO ACTION) | Değerlendirmeyi yazan kullanıcı |
| `rating` | `TINYINT` | Hayır | — | CHECK (`BETWEEN 1 AND 5`) | Puan (1–5) |
| `comment` | `NVARCHAR(1000)` | Evet | — | — | Değerlendirme yorumu |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

---

## 5. Pazaryeri Modülü (`sql/05_shop.sql`) — Sorumlu: Büşra

### 5.1. `product_categories`
Mağaza ürün kategorilerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_product_categories`) | Kategori birincil anahtarı |
| `name` | `NVARCHAR(60)` | Hayır | — | UNIQUE (`uq_product_categories_name`) | Kategori adı |

### 5.2. `products`
Satışa sunulan ürünleri ve stok bilgilerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_products`) | Ürün birincil anahtarı |
| `category_id` | `INT` | Hayır | — | FK → `product_categories(id)` (`fk_products_category`) | Ürünün kategorisi |
| `name` | `NVARCHAR(100)` | Hayır | — | UNIQUE (`uq_products_name`) | Ürün adı |
| `description` | `NVARCHAR(300)` | Evet | — | — | Ürün açıklaması |
| `price` | `DECIMAL(10,2)` | Hayır | — | CHECK (`price > 0`) | Güncel birim fiyat |
| `stock` | `INT` | Hayır | `0` | CHECK (`stock >= 0`) | Stok adedi |
| `is_deleted` | `BIT` | Hayır | `0` | — | Yumuşak silme bayrağı |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

- **İndeks:** `ix_products_category_id (category_id)`

### 5.3. `orders`
Kullanıcı siparişlerini tutar (toplam tutar saklanmaz, `fn_order_total` ile hesaplanır).

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_orders`) | Sipariş birincil anahtarı |
| `user_id` | `INT` | Hayır | — | FK → `users(id)` (`fk_orders_user`) | Siparişi veren kullanıcı |
| `address_id` | `INT` | Hayır | — | FK → `addresses(id)` (`fk_orders_address`) | Teslimat adresi |
| `status` | `NVARCHAR(20)` | Hayır | `N'pending'` | CHECK (`IN (N'pending', N'confirmed', N'shipped', N'delivered', N'cancelled')`) | Sipariş durumu |
| `payment_status` | `NVARCHAR(20)` | Hayır | `N'unpaid'` | CHECK (`IN (N'unpaid', N'paid', N'refunded')`) | Ödeme durumu |
| `order_date` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Sipariş tarihi |
| `created_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Oluşturulma zamanı |
| `updated_at` | `DATETIME2(0)` | Hayır | `SYSDATETIME()` | — | Son güncelleme zamanı |

- **İndeksler:** `ix_orders_user_id (user_id)`, `ix_orders_address_id (address_id)`

### 5.4. `order_items`
Her bir siparişteki ürün kalemlerini tutar.

| Sütun | Veri Tipi | Null | Varsayılan | Kısıtlar | Açıklama |
| --- | --- | --- | --- | --- | --- |
| `id` | `INT IDENTITY(1,1)` | Hayır | — | PK (`pk_order_items`) | Sipariş kalemi birincil anahtarı |
| `order_id` | `INT` | Hayır | — | FK → `orders(id)` (`fk_order_items_order`, CASCADE), UNIQUE (`order_id, product_id`) | Bağlı sipariş |
| `product_id` | `INT` | Hayır | — | FK → `products(id)` (`fk_order_items_product`), UNIQUE (`order_id, product_id`) | Sipariş edilen ürün |
| `quantity` | `INT` | Hayır | — | CHECK (`quantity > 0`) | Adet |
| `unit_price` | `DECIMAL(10,2)` | Hayır | — | CHECK (`unit_price > 0`) | Sipariş anındaki birim fiyat |

- **İndeks:** `ix_order_items_product_id (product_id)`