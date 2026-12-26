# Rapor Bölümü: Büşra

**Sorumlu olduğum modüller:** Kullanıcı ve Konum, Pazaryeri (basit mağaza)
**Dosyalarım:** `sql/01_core.sql`, `sql/05_shop.sql`, `sql/06_advanced_busra.sql`, `sql/07_roles.sql`, `sql/seed/01_seed_core.sql`, `sql/seed/04_seed_shop.sql`, `sql/queries/busra_queries.sql`, `sql/queries/c3_test.sql`, `sql/queries/rollback_test.sql`, `benchmarks/`

## 1. Kapsam

Bu bölüm iki modülü ve üç konuyu anlatır:

- **Kullanıcı ve Konum:** `roles`, `users`, `districts`, `addresses`. Tüm diğer modüller bu tablolara bağlanır.
- **Pazaryeri:** `product_categories`, `products`, `orders`, `order_items`. Sepet ve ödeme entegrasyonu kapsam dışıdır, ödeme siparişin `payment_status` alanıdır.
- **Konum sorguları, performans ve yetkilendirme:** `geography` veri tipi, spatial index ve benchmark, transaction, trigger, function, view ve veritabanı rolleri.

Tüm zaman damgaları ortak kurala uyar: tarih ve saat için `DATETIME2(0)`, `created_at` ve `updated_at` için `NOT NULL DEFAULT SYSDATETIME()`. Her `UPDATE` işleminde `updated_at` ayrıca güncellenir, çünkü `DEFAULT` yalnızca `INSERT`'te çalışır.

## 2. Şema

```mermaid
erDiagram
    roles ||--o{ users : "role_id"
    users ||--o{ addresses : "user_id"
    districts ||--o{ addresses : "district_id"
    addresses ||--o{ orders : "address_id"
    orders ||--|{ order_items : "order_id"
    products ||--o{ order_items : "product_id"
    product_categories ||--o{ products : "category_id"
```

| Tablo | Açıklama | Önemli sütunlar |
| --- | --- | --- |
| `roles` | Uygulama rolleri (owner, caregiver, veterinarian, admin) | `name` (UNIQUE) |
| `users` | Kullanıcı hesapları | `email` (UNIQUE), `password_hash`, `is_deleted` |
| `districts` | Elazığ'ın 11 ilçesi | `name` (UNIQUE) |
| `addresses` | Adres ve konum | `location` (`GEOGRAPHY`, SRID 4326), `is_deleted` |
| `product_categories` | Ürün kategorileri | `name` (UNIQUE) |
| `products` | Ürünler ve stok | `price`, `stock`, `is_deleted` |
| `orders` | Siparişler | `status`, `payment_status`, `order_date` |
| `order_items` | Sipariş kalemleri | `quantity`, `unit_price` |

### Tasarım kararları

- **Sipariş toplamı saklanmaz.** Toplam, kalemlerden `fn_order_total` ile hesaplanır. Böylece aynı bilgi iki yerde tutulmaz (3NF) ve kalem değişince toplam tutarsız kalmaz.
- **`orders` içinde `user_id` yoktur.** Müşteri, teslimat adresinden (`addresses.user_id`) bulunur. İkisi birden tutulsaydı `address_id → user_id` geçişli bağımlılığı 3NF'yi bozardı ve iki değer çelişebilirdi. Bunun şartı, bir adresin sahibinin sonradan değiştirilmemesidir.
- **`order_items.unit_price` sipariş anındaki fiyatı saklar.** Ürün fiyatı sonradan değişse de eski siparişin tutarı değişmez.
- **Soft delete.** `users`, `addresses` ve `products` kayıtları silinmez, `is_deleted = 1` yapılır. Siparişler eski kullanıcı ve ürünlere bağlı kalmaya devam eder.
- **Parola düz metin saklanmaz.** Sütun adı `password_hash`'tir.
- **Uygulama rolleri ile veritabanı rolleri ayrıdır.** `roles` tablosu uygulama içindir, 7. bölümdeki roller SQL Server izinleri içindir.

## 3. Kısıtlar

| Tür | Kısıt | Amaç |
| --- | --- | --- |
| PRIMARY KEY | `pk_users`, `pk_addresses`, `pk_products`, `pk_orders` ... | Her tabloda `INT IDENTITY(1,1)` birincil anahtar |
| UNIQUE | `uq_users_email`, `uq_roles_name`, `uq_districts_name`, `uq_product_categories_name`, `uq_products_name` | Tekrarlanan e-posta ve adları engeller |
| UNIQUE (bileşik) | `uq_order_items_product (order_id, product_id)` | Aynı ürün bir siparişte tek satır olur |
| FOREIGN KEY | `fk_users_role`, `fk_addresses_user`, `fk_addresses_district`, `fk_products_category`, `fk_orders_address`, `fk_order_items_order`, `fk_order_items_product` | Referans bütünlüğü |
| ON DELETE CASCADE | `fk_order_items_order` | Sipariş silinince kalemleri de gider |
| CHECK | `ck_users_email`, `ck_users_phone` | E-posta biçimi, telefonda yalnızca rakam, `+` ve boşluk |
| CHECK | `ck_products_price` (`price > 0`), `ck_products_stock` (`stock >= 0`) | Geçersiz fiyat ve negatif stoğu engeller |
| CHECK | `ck_orders_status`, `ck_orders_payment` | Yalnızca tanımlı durum değerleri |
| CHECK | `ck_order_items_qty`, `ck_order_items_price` | Miktar ve fiyat sıfırdan büyük |
| CHECK | `ck_addresses_location` | Konum kısıtı (4. bölüm) |
| DEFAULT | `is_deleted = 0`, `stock = 0`, `status = 'pending'`, `payment_status = 'unpaid'`, zaman damgaları `SYSDATETIME()` | Varsayılan değerler |
| INDEX | `ix_users_role_id`, `ix_addresses_user_id`, `ix_addresses_district_id`, `ix_products_category_id`, `ix_orders_address_id`, `ix_order_items_product_id` | Yabancı anahtar sütunlarında JOIN hızı |

## 4. Konum verisi

Konumlar `addresses.location` sütununda **`GEOGRAPHY`** tipiyle, **SRID 4326** (WGS 84) ile saklanır. Aşağıdaki `CHECK` kısıtı, konumun bir nokta olmasını, SRID'nin 4326 olmasını ve Elazığ'ı kapsayan kaba dikdörtgenin içinde kalmasını zorunlu kılar:

```sql
CONSTRAINT ck_addresses_location CHECK (
    location.STSrid = 4326
    AND location.STGeometryType() = 'Point'
    AND location.Lat  BETWEEN 38.2 AND 39.2
    AND location.Long BETWEEN 38.4 AND 40.4
)
```

Böylece Elazığ dışında bir koordinat (örneğin İstanbul) tabloya girmez.

> **Ekran görüntüsü 1:** İstanbul koordinatının reddedilmesi.
>
> ![](img/01-istanbul-hatasi.png)

**Spatial index:** `06_advanced_busra.sql` içinde `ix_addresses_location` indeksi `GEOGRAPHY_AUTO_GRID` ile oluşturulur. İndeks bilinçli olarak `01_core.sql`'de değil, ayrı dosyadadır; böylece benchmark'ta indeksten önceki ve sonraki durum karşılaştırılabilir. Spatial index oluştururken `sqlcmd` ile `-I` parametresi verilmelidir (`QUOTED_IDENTIFIER ON` gerekir).

## 5. Spatial index benchmark'ı

**Yöntem** (`benchmarks/01_spatial_benchmark.sql`): Asıl veritabanına dokunmadan ayrı bir `pati_bench` veritabanı kurulur. Elazığ sınırları içinde 1.000.000 sahte adres üretilir. `STDistance() <= yarıçap` sorgusu 1, 2, 5 ve 10 km yarıçapları için, her biri 20 farklı merkez noktasıyla çalıştırılır ve ortalama alınır. Önce ısınma turu atılır, ardından indeks yokken ve indeks oluşturulduktan sonra ölçüm yapılır. Sorgular `MAXDOP 1` ile tek iş parçacığında çalıştırılır, süre `SYSDATETIME()` farkından mikrosaniye olarak alınır.

**Sonuçlar** (`benchmarks/sonuc.md`, SQL Server 2022):

| Yarıçap | İndeksiz (ms) | İndeksli (ms) | Hızlanma |
| --- | --- | --- | --- |
| 1 km | 896,7 | 5,9 | 152 kat |
| 2 km | 901,5 | 13,6 | 66 kat |
| 5 km | 917,6 | 46,3 | 20 kat |
| 10 km | 910,7 | 148,9 | 6 kat |

**Yorum:**

- İndeksiz sorgu her yarıçapta yaklaşık 900 ms sürer, çünkü milyon satırın tamamında mesafe hesaplanır.
- İndeksli sürede ise yarıçap büyüdükçe artış görülür, çünkü daha fazla satır indeksten elenemez. Bu yüzden hızlanma 152 kattan 6 kata düşer.
- İki yöntem de aynı satır sayısını döndürdü, yani indeks sonucu değiştirmedi, yalnızca hızlandırdı.
- Uygulamanın kullandığı 1-5 km aralığında kazanç 20 ile 152 kat arasındadır.

> **Ekran görüntüsü 2:** Benchmark betiğinin son karşılaştırma tablosu (`=== 4. KARSILASTIRMA`).
>
> ![](img/02-benchmark-karsilastirma.png)
>
> Not: Bu görüntü farklı bir bilgisayarda (Windows, SQL Server 2022 Express) alınan ayrı bir çalıştırmadır. Süreler tablodakinden farklıdır.

## 6. Transaction, trigger, function ve view

### 6.1 `sp_place_order`: sipariş, kalemler ve stok düşümü tek transaction'da

```sql
EXEC dbo.sp_place_order
     @user_id = @uid, @address_id = @aid,
     @items_json = N'[{"product_id":1,"quantity":2},{"product_id":3,"quantity":1}]',
     @order_id = @oid OUTPUT;
```

Procedure önce girdiyi doğrular, hata yoksa transaction'ı açar:

1. Kullanıcı var mı, adres bu kullanıcıya ait mi?
2. JSON geçerli bir dizi mi, boş mu, miktarlar sıfırdan büyük mü?
3. Aynı ürün birden çok satırda gelirse miktarlar toplanır.
4. Ürünler var mı?
5. `BEGIN TRANSACTION`: stok `UPDLOCK, HOLDLOCK` ile kilitli okunup denetlenir, `orders` kaydı eklenir, ardından `order_items` eklenir. Kalem eklenince trigger stoğu düşürür.
6. `COMMIT`. Herhangi bir hata olursa `BEGIN CATCH` içinde `ROLLBACK` yapılır ve hata `THROW` ile üst katmana iletilir.

`SET XACT_ABORT ON` kullanıldığı için çalışma zamanı hatalarında transaction otomatik iptal olur.

| Hata kodu | Anlamı |
| --- | --- |
| 50010 | Kullanıcı bulunamadı |
| 50011 | Adres bu kullanıcıya ait değil |
| 50012 | Sipariş kalemleri geçerli bir JSON dizisi değil veya boş |
| 50013 | Miktar sıfırdan büyük olmalı |
| 50014 | Ürün bulunamadı |
| 50015 | Yetersiz stok |

Sipariş ve kalemler için uygulama rolünün doğrudan yazma izni yoktur, bu işlem `sp_place_order` ile yapılır.

> **Ekran görüntüsü 3:** Başarılı sipariş (`busra_queries.sql` A3): yeni sipariş numarası, toplam tutar (beklenen 869,70) ve düşen stoklar.
>
> ![](img/03-siparis-basarili.png)
>
> **Ekran görüntüsü 4:** Yetersiz stok hatası (`busra_queries.sql` A4): `error_no = 50015`.
>
> ![](img/04-yetersiz-stok.png)

**Rollback testi** (`sql/queries/rollback_test.sql`): tek bir transaction içinde sipariş ve geçerli bir kalem eklenir, ardından stok yetmeyen bir kalem denenir. `ck_products_stock` kısıtı 547 hatasını verir ve `ROLLBACK` ilk kalemi de geri alır. Temiz kurulumdan ve A3'ten sonra alınan sonuç:

| Aşama | Sipariş | Kalem | Mama stoğu | Yem stoğu |
| --- | --- | --- | --- | --- |
| Transaction öncesi | 7 | 14 | 38 | 60 |
| Transaction içinde | 8 | 15 | 37 | 60 |
| `ROLLBACK` sonrası | 7 | 14 | 38 | 60 |

### 6.2 Stok trigger'ları

**`trg_decrease_stock`: sipariş kalemi eklenince stok düşer**

`order_items` üzerinde `AFTER INSERT` trigger'ıdır. Eklenen satırları ürüne göre toplayıp `products.stock` değerinden düşer ve `updated_at` alanını günceller. Tek satırlık değil, çok satırlı `INSERT`'ler için de doğru çalışır, çünkü `inserted` tablosunu `GROUP BY` ile toplar.

Stok yetmezse trigger içindeki `UPDATE`, `ck_products_stock` kısıtına takılır ve işlem geri alınır. Bu, procedure'deki stok kontrolüne ek bir güvence katmanıdır.

**`trg_address_owner_fixed`: adresin sahibi değiştirilemez**

`addresses` üzerinde `AFTER UPDATE` trigger'ıdır. `user_id` değiştirilmek istenirse işlem geri alınır ve `50017` hatası verilir, böylece eski siparişler başka müşteriye geçmez.

**`trg_restore_stock_on_cancel`: sipariş iptal edilince stok geri gelir**

`orders` üzerinde `AFTER UPDATE` trigger'ıdır. Bir siparişin `status` değeri `cancelled` olduğunda, kalemlerdeki miktarlar ürüne göre toplanıp stoğa eklenir ve `updated_at` güncellenir. Stok yalnızca iptale geçişte eklenir; zaten iptal olan sipariş yeniden `cancelled` yapılırsa stok ikinci kez artmaz. İptal edilmiş sipariş başka bir duruma alınamaz: işlem geri alınır ve `50016` hatası verilir, aksi halde stok tutarsız kalırdı.

`sql/queries/c3_test.sql` betiği yeni bir sipariş verip iptal eder ve sonunda her şeyi geri alır. Beklenen sonuçlar:

| Test | Beklenen |
| --- | --- |
| T1 siparişte stok düşer | GEÇTİ |
| T2 iptalde stok ilk haline döner | GEÇTİ |
| T3 ikinci iptalde stok artmaz | GEÇTİ |
| T4 yeniden açma `50016` hatası verir | GEÇTİ |
| T5 veri değişmeden kalır | GEÇTİ |

> **Ekran görüntüsü 7:** `c3_test.sql` çıktısı (T1-T5 ve `t4_hata_no = 50016`).
>
> ![](img/07-iptal-stok-testi.png)

### 6.3 `fn_order_total` ve `vw_order_details`

- `fn_order_total(@order_id)`: bir siparişin `quantity * unit_price` toplamını döndürür, kalem yoksa 0 verir.
- `vw_order_details`: sipariş, müşteri, ilçe, kategori ve ürün bilgilerini 7 tabloyu birleştirerek tek görünümde sunar, satır ve sipariş toplamını da içerir.

### 6.4 `sp_find_nearby_places`: yakındaki müsait bakıcı ve veterinerler

| Parametre | Açıklama |
| --- | --- |
| `@lat`, `@lng` | Aranan nokta |
| `@radius_km` | Yarıçap (varsayılan 5) |
| `@provider_type` | `sitter`, `vet`, `clinic` ya da `NULL` (hepsi) |
| `@at` | Hangi zamandaki müsaitlik (boşsa şu an) |
| `@only_available` | 1: yalnızca o anda müsait olanlar, 0: hepsi |

Procedure `providers`, `addresses`, `users`, `districts` ve `availability` tablolarını birleştirir, sonuçları mesafeye göre sıralar ve `STDistance` ile km cinsinden uzaklığı verir. Gün numarası (1 = Pazartesi ... 7 = Pazar), `DATEFIRST` ayarından bağımsız olacak şekilde hesaplanır. Geçersiz koordinat (50020), geçersiz sağlayıcı türü (50021) ve sıfır veya negatif yarıçap (50022) için hata verir.

```sql
EXEC dbo.sp_find_nearby_places @lat = 38.6748, @lng = 39.2232, @radius_km = 2, @at = '2026-12-21T10:00:00';
```

> **Ekran görüntüsü 5:** Yukarıdaki çağrının sonucu.
>
> ![](img/05-yakindaki-yerler.png)

## 7. Roller ve izinler (`07_roles.sql`)

En az yetki ilkesiyle üç veritabanı rolü tanımlandı. İzinler `dbo` şeması düzeyinde verildiği için sonradan eklenen tablo ve procedure'ler için ayrıca izin yazmak gerekmez.

| Rol | İzinler | Kullanım |
| --- | --- | --- |
| `role_pati_readonly` | `SELECT`; `users.password_hash` sütunu **reddedilir** | Raporlama ve inceleme |
| `role_pati_app` | `SELECT`, `INSERT`, `UPDATE`, `EXECUTE`; `DELETE`, `users.role_id` güncelleme, `roles` yazma ve doğrudan sipariş/kalem ekleme **reddedilir** | API kullanıcısı (`pati_api`) |
| `role_pati_admin` | `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `EXECUTE` | Yönetim |

API'nin kullandığı `pati_api` login'i bilinçli olarak repoda **yoktur ve parola içermez**. Her üye kendi bilgisayarında elle oluşturur, parola `.env` dosyasında tutulur ve `.gitignore` ile repodan hariç bırakılır. `DELETE` yasağının sebebi, kayıtların soft delete ile kaldırılmasıdır.

Sütun yasağı nedeniyle salt okunur rol `users` tablosunda `SELECT *` ve `COUNT(*)` kullanamaz, izinli sütunları adıyla yazmalıdır (örneğin `COUNT(id)`).

Dosyadaki dokuz izin testi (`WITHOUT LOGIN` test kullanıcılarıyla, kalıcı veri değişikliği olmadan) şunları doğrular:

| Test | Beklenen sonuç |
| --- | --- |
| T1 readonly `SELECT` | İzin verildi |
| T2 readonly `INSERT` | Reddedildi |
| T3 app `INSERT` | İzin verildi |
| T4 app `DELETE` | Reddedildi |
| T5 admin `DELETE` | İzin verildi |
| T6 readonly `password_hash` okuma | Reddedildi (hata 230) |
| T7 app `role_id` güncelleme | Reddedildi (hata 230) |
| T8 app doğrudan kalem ekleme | Reddedildi (hata 229) |
| T9 app `sp_place_order` | İzin verildi (sipariş geri alınır) |

> **Ekran görüntüsü 6:** T1-T9 çıktısı ve rol üyeliği özeti.
>
> ![](img/06-rol-testleri.png)

## 8. Örnek sorgular (`sql/queries/busra_queries.sql`)

| Kod | İçerik |
| --- | --- |
| A1-A2 | `sp_find_nearby_places` denemeleri |
| A3-A4 | `sp_place_order`: başarılı sipariş ve yetersiz stok hatası |
| B1 | JOIN (view): bir siparişin ayrıntıları |
| B2 | JOIN + `GROUP BY`: kategori bazında ciro |
| B3 | JOIN: ilçe bazında sipariş sayısı ve tutarı |
| B4 | İlişkili alt sorgu: kategori ortalamasından pahalı ürünler |
| B5 | Pencere fonksiyonu: `RANK() OVER (PARTITION BY ...)` ile kategori içinde fiyat sırası |
| C1-C2 | `UPDATE` ve `DELETE` (transaction içinde, `ROLLBACK` ile veri değişmez) |
| C3 | Trigger denemesi: sipariş iptal edilince stoğun geri gelmesi (`ROLLBACK` ile veri değişmez) |

## 9. Ekran görüntüsü için sorgular

**Ekran görüntüsü 1: Elazığ dışı koordinatın reddedilmesi.** Beklenen: `ck_addresses_location` kısıtının ihlal edildiğini söyleyen hata (hata no 547).

```sql
USE pati_db;
GO
BEGIN TRANSACTION;
INSERT INTO addresses (user_id, district_id, title, address_line, location)
SELECT TOP (1) u.id, d.id, N'Test', N'İstanbul koordinatı denemesi',
       geography::Point(41.0082, 28.9784, 4326)
FROM users u CROSS JOIN districts d;
ROLLBACK TRANSACTION;
GO
```

Diğer ekran görüntüleri için `sql/queries/busra_queries.sql` dosyasındaki A1, A3 ve A4 sorgularını ve `sql/07_roles.sql` dosyasının 5. ve 6. bölümlerini çalıştırın. Ekran görüntüsü 7 için `sql/queries/c3_test.sql` dosyasını çalıştırın.

## 10. Sınırlamalar

- `role_pati_app`, `users` tablosuna admin rolüyle yeni kayıt ekleyebilir. Kayıt işlemi bir saklı yordama taşınarak kapatılabilir.
- Elazığ sınır kontrolü gerçek il sınırı değil, kaba bir dikdörtgendir. Sınır dışında kalan küçük köşe alanlar da kabul edilir.
- Benchmark sahte ve düzgün dağılmış veriyle yapıldı. Gerçek adresler mahallelerde kümelenir, bu yüzden indeksli süreler farklı çıkabilir.
