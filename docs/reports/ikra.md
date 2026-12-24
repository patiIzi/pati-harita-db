# Rapor Bölümü: İkra

**Sorumlu olduğum modüller:** Evcil Hayvan, Bakım Hizmeti ve Rezervasyon
**Ek sorumluluklarım:** Normalizasyon (`docs/normalization.md`), Veri Sözlüğü (`docs/data-dictionary.md`)
**Dosyalarım:** `sql/02_pets.sql`, `sql/03_care_booking.sql`, `sql/06_advanced_ikra.sql`, `sql/seed/02_seed_pets_care.sql`, `sql/queries/ikra_queries.sql`, `docs/normalization.md`, `docs/data-dictionary.md`

## 1. Kapsam

Bu bölüm iki modülü, ileri seviye SQL nesnelerini ve dokümantasyon çalışmalarını anlatır:

- **Evcil Hayvan:** `species`, `breeds`, `pets`, `vaccinations`, `health_records`.
- **Bakım Hizmeti ve Rezervasyon:** `providers`, `services`, `availability`, `bookings`.
- **İleri seviye SQL ve dokümantasyon:** Transaction'lı rezervasyon prosedürü, çakışma engelleyen trigger, sıradaki aşı fonksiyonu, sağlık özeti görünümü (view), 3NF normalizasyon analizi ve veri sözlüğü.

Tüm zaman damgaları proje standardına uyar: tarih ve saat için `DATETIME2(0)`, `created_at` ve `updated_at` için `NOT NULL DEFAULT SYSDATETIME()`. Her `UPDATE` işleminde `updated_at` ayrıca güncellenir.

## 2. Şema

> **ER Diyagramı:** Evcil Hayvan ve Bakım Hizmeti / Rezervasyon modüllerinin tabloları, anahtar alanları ve `users` / `addresses` bağlantıları.
>
> ![Şema](img/11-ikra-sema.jpeg)

| Tablo | Açıklama | Önemli sütunlar |
| --- | --- | --- |
| `species` | Hayvan türleri (Kedi, Köpek, Kuş vb.) | `name` (UNIQUE) |
| `breeds` | Türlere bağlı ırklar | `species_id`, `name` |
| `pets` | Evcil hayvan profilleri | `owner_id`, `breed_id`, `gender`, `weight_kg`, `is_neutered`, `is_deleted` |
| `vaccinations` | Aşı kayıtları | `pet_id`, `vaccine_name`, `administered_date`, `next_due_date` |
| `health_records` | Veteriner muayene ve sağlık geçmişi | `pet_id`, `visit_date`, `diagnosis`, `treatment` |
| `providers` | Bakıcı, veteriner ve klinik profilleri | `user_id`, `address_id`, `avg_rating`, `review_count` |
| `services` | Sağlayıcıların sunduğu hizmetler | `provider_id`, `price`, `duration_minutes`, `is_active` |
| `availability` | Sağlayıcı çalışma gün ve saat aralıkları | `provider_id`, `day_of_week`, `start_time`, `end_time`, `is_available` |
| `bookings` | Rezervasyon kayıtları | `user_id`, `pet_id`, `service_id`, `start_time`, `end_time`, `total_price`, `status`, `payment_status` |

### Tasarım kararları

- **`species` → `breeds` → `pets` ayrımı (3NF):** Hayvanın türü `pets` tablosunda tekrarlanmaz; `breed_id → species_id → species.name` geçişli bağımlılığı kırılmıştır.
- **`bookings.total_price` rezervasyon anındaki fiyatı saklar:** `services.price` sonradan değişse bile geçmiş rezervasyonların tutarı değişmez (tarihsel doğruluk).
- **`providers.avg_rating` ve `review_count` bilinçli denormalizasyon:** Harita ve listeleme sorgularında hız sağlamak için tutulur; tutarlılık Topluluk modülündeki `trg_update_avg_rating` trigger'ı ile otomatik sağlanır.
- **Soft delete:** `pets` ve `providers` kayıtları fiziksel olarak silinmez, `is_deleted = 1` yapılır. Böylece geçmiş rezervasyon ve sağlık kayıtları bozulmaz.
- **Örnek veri hacmi (`02_seed_pets_care.sql`):** 3 tür, 7 ırk, 6 evcil hayvan, 6 aşı, 4 sağlık kaydı, 10 sağlayıcı, 13 hizmet, 17 müsaitlik aralığı ve 6 rezervasyon kaydı eklendi.

## 3. Kısıtlar

| Tür | Kısıt | Amaç |
| --- | --- | --- |
| PRIMARY KEY | `pk_species`, `pk_breeds`, `pk_pets`, `pk_vaccinations`, `pk_health_records`, `pk_providers`, `pk_services`, `pk_availability`, `pk_bookings` | Her tabloda `INT IDENTITY(1,1)` birincil anahtar |
| UNIQUE | `uq_species_name`, `uq_providers_user` | Tekrarlanan tür adlarını ve bir kullanıcının birden fazla sağlayıcı profili açmasını engeller |
| UNIQUE (bileşik) | `uq_breeds_species (species_id, name)` | Aynı tür altında aynı ırkın tekrarlanmasını engeller |
| FOREIGN KEY | `fk_breeds_species`, `fk_pets_owner`, `fk_pets_breed`, `fk_vaccinations_pet`, `fk_health_records_pet`, `fk_providers_user`, `fk_providers_address`, `fk_services_provider`, `fk_availability_provider`, `fk_bookings_user`, `fk_bookings_pet`, `fk_bookings_service` | Referans bütünlüğü |
| CHECK | `ck_pets_gender`, `ck_pets_weight` | Geçerli cinsiyet değeri ve pozitif ağırlık |
| CHECK | `ck_vaccinations_dates` | `next_due_date >= administered_date` |
| CHECK | `ck_providers_type`, `ck_providers_rating`, `ck_providers_reviews` | Sağlayıcı türü (`sitter`, `vet`, `clinic`), puan (0–5) ve negatif olmayan yorum sayısı |
| CHECK | `ck_services_price`, `ck_services_duration` | Pozitif hizmet ücreti ve süresi |
| CHECK | `ck_availability_day`, `ck_availability_time` | Gün aralığı (`1..7`) ve `end_time > start_time` |
| CHECK | `ck_bookings_time`, `ck_bookings_price`, `ck_bookings_status`, `ck_bookings_payment` | Geçerli saat aralığı, negatif olmayan tutar, tanımlı rezervasyon ve ödeme durumları |
| DEFAULT | `gender = 'unknown'`, `is_neutered = 0`, `is_deleted = 0`, `avg_rating = 0.00`, `review_count = 0`, `is_active = 1`, `is_available = 1`, `status = 'pending'`, `payment_status = 'unpaid'`, zaman damgaları `SYSDATETIME()` | Varsayılan değerler |
| INDEX | `ix_breeds_species_id`, `ix_pets_owner_id`, `ix_pets_breed_id`, `ix_vaccinations_pet_id`, `ix_health_records_pet_id`, `ix_providers_address_id`, `ix_services_provider_id`, `ix_availability_provider_id`, `ix_bookings_user_id`, `ix_bookings_pet_id`, `ix_bookings_service_id` | Yabancı anahtar sütunlarında JOIN hızı |

## 4. Normalizasyon ve veri sözlüğü

- **Normalizasyon (`docs/normalization.md`):** Tüm 5 modül ve 23 tablo için **1NF, 2NF ve 3NF** uyumluluğu belgelenmiştir. Tekrarlayan sütun gruplarının `availability`, `vaccinations`, `health_records` gibi tablolara ayrılması, N:M tablolarında kısmi bağımlılıkların önlenmesi ve geçişli bağımlılıkların kırılması somut örneklerle açıklanmıştır.
- **Veri Sözlüğü (`docs/data-dictionary.md`):** Veritabanındaki tüm tabloların sütun adları, veri tipleri, NULL izinleri, varsayılan değerleri ve kısıtları tek belge altında toplanmıştır.

## 5. Transaction, trigger, function ve view (`06_advanced_ikra.sql`)

### 5.1 `sp_create_booking`: rezervasyon ve ödeme durumunu tek transaction'da kaydetme

```sql
EXEC dbo.sp_create_booking
     @user_id = @uid,
     @pet_id = @pid,
     @service_id = @sid,
     @start_time = '2026-12-22T10:00:00',
     @payment_status = N'paid',
     @booking_id = @new_bid OUTPUT;
```

Procedure önce girdileri doğrular, ardından transaction'ı açar:

1. Kullanıcı var mı ve silinmemiş mi?
2. Evcil hayvan bu kullanıcıya ait mi ve silinmemiş mi?
3. Hizmet var mı ve `is_active = 1` mi? (Hizmetin güncel fiyatı `@price` ve süresi `@duration` alınır.)
4. `@start_time` boş mu?
5. `@payment_status` geçerli mi (`unpaid`, `paid`, `refunded`)?
6. `@end_time`, `@start_time` üzerine hizmet süresi (`duration_minutes`) eklenerek hesaplanır.
7. `BEGIN TRANSACTION`: `bookings` kaydı `pending` durumuyla eklenir. Çakışma varsa `trg_booking_overlap` trigger'ı `50030` hatası fırlatır.
8. `COMMIT`. Herhangi bir hata olursa `BEGIN CATCH` içinde `ROLLBACK` yapılır ve hata `THROW` ile üst katmana iletilir.

`SET XACT_ABORT ON` kullanıldığı için çalışma zamanı hatalarında transaction otomatik iptal olur.

| Hata kodu | Anlamı |
| --- | --- |
| 50030 | Sağlayıcının seçilen saat aralığında zaten başka bir rezervasyonu var (`trg_booking_overlap`) |
| 50031 | Kullanıcı bulunamadı |
| 50032 | Evcil hayvan bu kullanıcıya ait değil veya bulunamadı |
| 50033 | Hizmet bulunamadı veya aktif değil |
| 50034 | Geçerli bir başlangıç zamanı girilmelidir |
| 50035 | Geçersiz ödeme durumu |

> **Ekran görüntüsü 1:** Başarılı rezervasyon (`ikra_queries.sql` A3): yeni rezervasyon numarası ve eklenen kayıt.
>
> ![](img/08-basarili-rezervasyon.png)

### 5.2 `trg_booking_overlap`: çakışan rezervasyonların engellenmesi

`bookings` üzerinde `AFTER INSERT, UPDATE` trigger'ıdır. Eklenen veya güncellenen rezervasyonun bağlı olduğu sağlayıcının (`services.provider_id`), iptal edilmemiş (`status <> 'cancelled'`) başka bir rezervasyonuyla zaman aralığı kesişiyorsa (`i.start_time < b.end_time AND i.end_time > b.start_time`) **`50030`** hatası fırlatır ve işlemi geri alır.

Bu kontrol hem `sp_create_booking` üzerinden hem de doğrudan `INSERT`/`UPDATE` ile yapılan işlemlerde veri tutarlılığını garanti eder.

> **Ekran görüntüsü 2:** Çakışan saatte rezervasyon denemesi (`ikra_queries.sql` A4): `error_no = 50030`.
>
> ![](img/09-cakisma-hatasi.png)

### 5.3 `fn_next_vaccine_due` ve `vw_pet_health_summary`

- **`fn_next_vaccine_due(@pet_id)`:** Belirtilen evcil hayvanın gelecekteki (`next_due_date >= SYSDATETIME()`) en yakın aşı tarihini (`MIN(next_due_date)`) döndürür.
- **`vw_pet_health_summary`:** `pets`, `users`, `breeds` ve `species` tablolarını birleştirir; `is_deleted = 0` olan hayvanlar için sahip adı, tür, ırk, fiziksel bilgiler, sıradaki aşı tarihi (`fn_next_vaccine_due`), toplam aşı sayısı, sağlık kaydı sayısı ve son muayene tarihini tek görünümde sunar.

> **Ekran görüntüsü 3:** Sağlık özeti görünümü (`ikra_queries.sql` A1): `vw_pet_health_summary` çıktısı.
>
> ![](img/10-saglik-ozeti.png)

## 6. Örnek sorgular (`sql/queries/ikra_queries.sql`)

| Kod | İçerik |
| --- | --- |
| A1 | View denemesi: `vw_pet_health_summary` ile tüm hayvanların sağlık ve sonraki aşı özeti |
| A2 | Function denemesi: `fn_next_vaccine_due` ile Tarçın'ın bir sonraki aşı tarihi |
| A3 | `sp_create_booking`: başarılı yeni rezervasyon senaryosu |
| A4 | Trigger hata denemesi: aynı sağlayıcıya çakışan saatte rezervasyon (`50030`) |
| B1 | JOIN: rezervasyon ayrıntıları (müşteri, hayvan, sağlayıcı, hizmet, ilçe) |
| B2 | JOIN + `GROUP BY`: sağlayıcı tipine göre toplam rezervasyon geliri (iptaller hariç) |
| B3 | Alt sorgu (subquery): kendi türünün ortalama kilosundan ağır hayvanlar |
| B4 | Pencere fonksiyonu: `RANK() OVER (PARTITION BY ...)` ile sağlayıcı tipi içinde hizmet fiyat sırası |
| C1 | `UPDATE`: 200 TL altındaki hizmetlere %10 zam (transaction içinde, `ROLLBACK` ile veri değişmez) |
| C2 | `DELETE`: iptal edilmiş rezervasyonu silme (transaction içinde, `ROLLBACK` ile veri değişmez) |

## 7. Ekran görüntüsü için sorgular

Tüm ekran görüntüleri `sql/queries/ikra_queries.sql` dosyasından alınmıştır:

- **Ekran görüntüsü 1 (`08-basarili-rezervasyon.png`):** **A3** sorgu bloğu.
- **Ekran görüntüsü 2 (`09-cakisma-hatasi.png`):** **A4** sorgu bloğu (`error_no = 50030` beklenir).
- **Ekran görüntüsü 3 (`10-saglik-ozeti.png`):** **A1** sorgu bloğu (`vw_pet_health_summary`).

## 8. Sınırlamalar

- `trg_booking_overlap` aynı sağlayıcının çakışan rezervasyonlarını engeller; ancak bir sağlayıcının `availability` (müsaitlik) tablosunda tanımlı çalışma gün ve saatleri dışındaki rezervasyonları `sp_create_booking` içinde henüz zorunlu kılmamaktadır.
- `fn_next_vaccine_due` yalnızca bugünden sonraki (`>= SYSDATETIME()`) en yakın aşıyı döndürür; tarihi geçmiş (gecikmiş) aşılar için ayrı bir uyarı fonksiyonu kapsam dışında bırakılmıştır.
- `sp_create_booking` zaman aralığını `services.duration_minutes` üzerinden otomatik hesaplar; özel süre gerektiren hizmetler için ek parametre bulunmamaktadır.