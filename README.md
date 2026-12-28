# 🐾 Pati İzi: Konum Tabanlı Evcil Hayvan Bakım, Topluluk ve Mağaza Veritabanı

![SQL Server](https://img.shields.io/badge/SQL%20Server-2022-CC2927?logo=microsoftsqlserver&logoColor=white)
![T-SQL](https://img.shields.io/badge/dil-T--SQL-0078D4)
![Konum](https://img.shields.io/badge/kapsam-Elaz%C4%B1%C4%9F-0f6b62)

Evcil hayvan sahiplerini, bakıcıları ve veterinerleri tek bir ilişkisel veritabanında buluşturan bir Microsoft SQL Server projesi. Seçilen konuma yakın bakıcı ve klinikleri `geography` veri tipiyle bulur, rezervasyon ve hizmet sonrası değerlendirmeleri yönetir, topluluk etkileşimini ve basit bir ürün mağazasını içerir. Konum kapsamı Elazığ ilidir (11 ilçe).

Fırat Üniversitesi BMÜ329 Veri Tabanı Sistemleri dersinin dönem projesi olarak geliştirilmiştir (Grup 8). Ayrıntılı anlatım: [`docs/reports/PatiIzi_Rapor.docx`](docs/reports/PatiIzi_Rapor.docx). **Projenin odağı veritabanı tasarımı ve SQL programlamadır.** Web API ve harita sayfası, veritabanı işlemlerinin uygulama üzerinden çalıştığını göstermek için hazırlanmış ince bir katmandır.

## Proje Kapsamı

### Aktörler
- **Evcil hayvan sahibi:** hayvanını kaydeder, bakıcı arar, rezervasyon yapar, alışveriş yapar
- **Bakıcı:** hizmet ve müsaitlik tanımlar, rezervasyonları yönetir
- **Veteriner / klinik:** konumuyla listelenir, hizmet sunar
- **Admin:** kullanıcı ve içerik denetimi yapar, ürün ve stokları yönetir

### Modüller
1. **Kullanıcı ve Konum:** kullanıcılar, roller, ilçeler, adresler ve koordinatlar
2. **Evcil Hayvan:** hayvan profili, tür/ırk, aşı ve sağlık kayıtları
3. **Bakım Hizmeti ve Rezervasyon:** bakıcı/klinik profilleri, hizmetler, müsaitlik, rezervasyon
4. **Topluluk:** gönderiler, yorumlar, beğeniler, etkinlikler, hizmet sonrası değerlendirmeler
5. **Pazaryeri (basit mağaza):** mama, kap, tasma gibi ürünler, kategoriler, stok, sipariş

### Kapsam dışı (süre kısıtı nedeniyle)
Chatbot, Mesajlaşma ve Bildirim modülü, sepet, ayrı satıcı yönetimi, gerçek ödeme entegrasyonu, mahalle tablosu, Docker ile uygulama paketleme.

### Konum özellikleri
- SQL Server `geography` veri tipi, SRID **4326**, spatial index
- `STDistance()` ile "X km çevremdeki müsait bakıcılar ve klinikler"
- Spatial index öncesi ve sonrası performans karşılaştırması (`/benchmarks`)

## Özellikler

| Özellik | Açıklama | Nesne | Sorumlu |
| --- | --- | --- | --- |
| Yakındaki yerler | Seçilen noktanın belirli km çevresindeki müsait bakıcı ve klinikler | `sp_find_nearby_places` | Büşra |
| Sipariş oluşturma (transaction) | Sipariş, kalemleri ve stok düşümünün tek işlemde kaydı | `sp_place_order` | Büşra |
| Sipariş toplamı | Bir siparişin kalemlerinden toplam tutar | `fn_order_total` | Büşra |
| Stok düşme | Sipariş kalemi eklenince ürün stokunun azaltılması | `trg_decrease_stock` | Büşra |
| İptalde stok iadesi | İptal edilen siparişin stoğunun geri eklenmesi, yeniden açmanın engellenmesi | `trg_restore_stock_on_cancel` | Büşra |
| Adres sahibi koruması | Bir adresin sahibinin değiştirilememesi | `trg_address_owner_fixed` | Büşra |
| Sipariş detayı | Sipariş, müşteri ve ürün bilgilerini birleştiren görünüm | `vw_order_details` | Büşra |
| Rezervasyon oluşturma (transaction) | Kontrollerin ardından rezervasyon ve ödeme durumunun tek işlemde kaydı | `sp_create_booking` | İkra |
| Çakışma kontrolü | Aynı sağlayıcıya aynı saatte ikinci rezervasyonun engellenmesi | `trg_booking_overlap` | İkra |
| Sıradaki aşı | Bir hayvanın bir sonraki aşı tarihi | `fn_next_vaccine_due` | İkra |
| Sağlık özeti | Hayvan, aşı ve sağlık kayıtlarını birleştiren görünüm | `vw_pet_health_summary` | İkra |
| Yorum ekleme (transaction) | Yalnızca tamamlanmış rezervasyona yorum ve puan güncellemesinin tek işlemde kaydı | `sp_add_review` | Nurşin |
| Ortalama puan | Bir sağlayıcının ortalama puanı | `fn_avg_rating` | Nurşin |
| Puan güncelleme | Yeni yorumda sağlayıcının `avg_rating` ve `review_count` alanlarının güncellenmesi | `trg_update_avg_rating` | Nurşin |
| En yüksek puanlılar | Puana göre sıralı sağlayıcı görünümü | `vw_top_rated` | Nurşin |
| Konum indeksi ve ölçüm | Spatial index ve öncesi/sonrası süre karşılaştırması | `ix_addresses_location` | Büşra |
| Yetkilendirme | Rollere göre izinler (okuma, yazma, yönetici) | `07_roles.sql` | Büşra |

## Veritabanı Yapısı

Beş modülde 23 tablo vardır. E-R diyagramı ve ilişkisel şema raporun 3. ve 4. bölümlerindedir.

| Tablo | Açıklama | Bağlantılar | Sorumlu |
| --- | --- | --- | --- |
| `roles` | Kullanıcı rolleri (sahip, bakıcı, veteriner, admin) | — | Büşra |
| `users` | Kullanıcı hesapları | `role_id` → `roles` | Büşra |
| `districts` | Elazığ'ın 11 ilçesi | — | Büşra |
| `addresses` | Adres ve konum (`geography`) | `user_id` → `users` · `district_id` → `districts` | Büşra |
| `product_categories` | Ürün kategorileri | — | Büşra |
| `products` | Ürünler ve stok | `category_id` → `product_categories` | Büşra |
| `orders` | Siparişler (müşteri, adres üzerinden bulunur) | `address_id` → `addresses` | Büşra |
| `order_items` | Sipariş kalemleri | `order_id` → `orders` · `product_id` → `products` | Büşra |
| `species` | Hayvan türleri | — | İkra |
| `breeds` | Irklar | `species_id` → `species` | İkra |
| `pets` | Evcil hayvanlar | `owner_id` → `users` · `breed_id` → `breeds` | İkra |
| `vaccinations` | Aşı kayıtları | `pet_id` → `pets` | İkra |
| `health_records` | Sağlık kayıtları | `pet_id` → `pets` | İkra |
| `providers` | Bakıcı ve klinik profilleri | `user_id` → `users` · `address_id` → `addresses` | İkra |
| `services` | Sunulan hizmetler ve fiyatları | `provider_id` → `providers` | İkra |
| `availability` | Müsaitlik aralıkları | `provider_id` → `providers` | İkra |
| `bookings` | Rezervasyonlar | `user_id` → `users` · `pet_id` → `pets` · `service_id` → `services` | İkra |
| `posts` | Topluluk gönderileri | `user_id` → `users` | Nurşin |
| `comments` | Gönderi yorumları ve yanıtları | `post_id` → `posts` · `user_id` → `users` · `parent_comment_id` → `comments` | Nurşin |
| `likes` | Gönderi ve yorum beğenileri | `user_id` → `users` · `post_id` → `posts` **veya** `comment_id` → `comments` | Nurşin |
| `events` | Topluluk etkinlikleri | `organizer_id` → `users` | Nurşin |
| `event_participants` | Etkinlik katılımcıları | `event_id` → `events` · `user_id` → `users` | Nurşin |
| `reviews` | Hizmet sonrası değerlendirme (bir rezervasyona bir yorum) | `booking_id` → `bookings` (`UNIQUE`) · `provider_id` → `providers` · `reviewer_id` → `users` | Nurşin |

### Modüller arası bağımlılıklar
- `providers.avg_rating` ve `providers.review_count` sütunları İkra'nın tablosundadır, Nurşin'in `trg_update_avg_rating` trigger'ı günceller.
- `sp_find_nearby_places` (Büşra), İkra'nın `providers` ve kendi `addresses` tablosunu birlikte kullanır.
- `reviews.booking_id` (Nurşin), İkra'nın `bookings` tablosuna bağlanır.

Tablo ve sütun adları, veri tipleri, silme kuralları ve nesne adları [`docs/schema-contract.md`](docs/schema-contract.md) belgesinde tanımlıdır. Belge ile kod arasında çelişki olursa belge esas alınır.

## Proje Yapısı

```
pati-harita-db/
├── sql/
│   ├── 01_core.sql                 # roles, users, districts, addresses
│   ├── 02_pets.sql                 # species, breeds, pets, vaccinations, health_records
│   ├── 03_care_booking.sql         # providers, services, availability, bookings
│   ├── 04_community.sql            # posts, comments, likes, events, event_participants, reviews
│   ├── 05_shop.sql                 # product_categories, products, orders, order_items
│   ├── 06_advanced_busra.sql       # procedure, function, trigger, view, index, spatial index
│   ├── 06_advanced_ikra.sql        # procedure, function, trigger, view
│   ├── 06_advanced_nursin.sql      # procedure, function, trigger, view
│   ├── 07_roles.sql                # roller ve izinler
│   ├── seed/                       # örnek veri (kurulum sırası dosya adındadır)
│   │   ├── 01_seed_core.sql
│   │   ├── 02_seed_pets_care.sql
│   │   ├── 03_seed_community.sql
│   │   └── 04_seed_shop.sql
│   └── queries/                    # örnek sorgular ve test betikleri
│       ├── busra_queries.sql
│       ├── ikra_queries.sql
│       ├── nursin_queries.sql
│       ├── c3_test.sql                 # stok trigger testleri
│       ├── rollback_test.sql           # sipariş ROLLBACK testi
│       ├── booking_rollback_test.sql   # rezervasyon ROLLBACK testi
│       └── address_owner_test.sql      # adres sahibi trigger testi
├── benchmarks/                     # spatial index öncesi/sonrası ölçümler
├── api/                            # Web API
├── frontend/                       # Elazığ harita sayfası
├── docs/
│   ├── schema-contract.md
│   ├── er-diagram.md
│   ├── normalization.md
│   ├── data-dictionary.md
│   └── reports/                    # rapor bölümleri, birleşik rapor ve ekran görüntüleri
└── README.md
```

### Dosya sorumluları

| Dosya veya klasör | Sorumlu |
| --- | --- |
| `sql/01_core.sql`, `sql/05_shop.sql` | Büşra |
| `sql/02_pets.sql`, `sql/03_care_booking.sql` | İkra |
| `sql/04_community.sql` | Nurşin |
| `sql/06_advanced_busra.sql`, `sql/07_roles.sql` | Büşra |
| `sql/06_advanced_ikra.sql` | İkra |
| `sql/06_advanced_nursin.sql` | Nurşin |
| `sql/seed/01_seed_core.sql`, `sql/seed/04_seed_shop.sql`, `sql/queries/busra_queries.sql` | Büşra |
| `sql/seed/02_seed_pets_care.sql`, `sql/queries/ikra_queries.sql` | İkra |
| `sql/seed/03_seed_community.sql`, `sql/queries/nursin_queries.sql` | Nurşin |
| `benchmarks/` | Büşra |
| `api/`, `frontend/`, `docs/er-diagram.md` | Nurşin |
| `docs/normalization.md`, `docs/data-dictionary.md` | İkra |
| `docs/schema-contract.md`, `README.md` | Ortak |
| `docs/reports/` | Ortak (her üye kendi dosyasını yazar) |

## Kurulum

### Gereksinimler
- Microsoft SQL Server 2022 (Express sürümü yeterlidir)
- Windows'ta SQL Server Management Studio (SSMS). **SSMS yalnızca Windows'ta çalışır.** Linux ve macOS'ta SQL Server'ı Docker ile çalıştırın, bağlanmak için VS Code'un MSSQL eklentisini ya da DBeaver'ı kullanın
- API için Node.js ve npm
- API bağlantısı için SQL Server'da TCP/IP ve SQL Server kimlik doğrulaması (mixed mode) açık olmalıdır
- Harita sayfasını açmak için Python 3 (ya da başka bir yerel web sunucusu)

### Linux veya macOS için SQL Server (Docker)

```bash
docker run -e "ACCEPT_EULA=Y" -e "MSSQL_SA_PASSWORD=<guclu-parola>" \
  -p 1433:1433 --name pati-sql -d mcr.microsoft.com/mssql/server:2022-latest
```

Parolayı repoya yazmayın, her üye kendi bilgisayarında kendi parolasını belirler.

### Adımlar

1. Depoyu klonlayın:

   ```bash
   git clone https://github.com/patiIzi/pati-harita-db.git
   ```

2. Veritabanını Türkçe sıralamayla oluşturun:

   ```sql
   CREATE DATABASE pati_db COLLATE Turkish_CI_AS;
   ```

3. Betikleri aşağıdaki sırayla çalıştırın. Sıra, yabancı anahtar bağımlılıklarına göre belirlenmiştir. Örnek veri, trigger'lar devreye girmeden yüklensin diye `06` dosyalarından önce çalışır.

   | Sıra | Dosya | İçerik |
   | --- | --- | --- |
   | 1 | `01_core.sql` | `roles`, `users`, `districts`, `addresses` |
   | 2 | `02_pets.sql` | `species`, `breeds`, `pets`, `vaccinations`, `health_records` |
   | 3 | `03_care_booking.sql` | `providers`, `services`, `availability`, `bookings` |
   | 4 | `04_community.sql` | `posts`, `comments`, `likes`, `events`, `event_participants`, `reviews` |
   | 5 | `05_shop.sql` | `product_categories`, `products`, `orders`, `order_items` |
   | 6 | `seed/01` ... `seed/04` | Örnek veri (numara sırasıyla) |
   | 7 | `06_advanced_busra.sql`, `06_advanced_ikra.sql`, `06_advanced_nursin.sql` | Procedure, function, trigger, view, index |
   | 8 | `07_roles.sql` | Roller ve izinler |

4. Örnek sorgular ve testler için `sql/queries/` klasöründeki dosyaları çalıştırın. Bazı betikler veriyi kalıcı olarak değiştirir (örnek sipariş ve rezervasyon ekleme, `nursin_queries.sql` içindeki `UPDATE` / `DELETE`). Raporla aynı çıktıları almak için temiz örnek veriyle başlayın.
5. API için SQL Server'da bir kez `pati_api` login'ini oluşturun (parolayı repoya yazmayın), ardından `07_roles.sql` dosyasını tekrar çalıştırın:

   ```sql
   USE master;
   CREATE LOGIN pati_api WITH PASSWORD = '<guclu-parola>', CHECK_POLICY = ON;
   ```

6. `api/.env` dosyasını oluşturun:

   ```env
   DB_SERVER=localhost
   DB_DATABASE=pati_db
   DB_USER=pati_api
   DB_PASSWORD=<guclu-parola>
   # Yalnızca adlandırılmış örnek kullanıyorsanız (örn. SQL Server Express):
   # DB_INSTANCE=SQLEXPRESS
   PORT=3000
   ```

7. API'yi başlatın ve bağlantıyı kontrol edin:

   ```bash
   cd api
   npm install
   node server.js
   # ayrı bir terminalde
   curl http://localhost:3000/health
   ```

8. API çalışırken, ayrı bir terminalde harita sayfasını yerel sunucuyla açın (dosyaya çift tıklamayın, harita karoları yüklenmeyebilir):

   ```bash
   cd frontend
   python3 -m http.server 8000
   ```

   Ardından tarayıcıda `http://localhost:8000` adresine gidin.

## Web API

| Yöntem ve adres | İşlev |
| --- | --- |
| `GET /health` | API ve veritabanı bağlantı kontrolü |
| `GET /places` | Haritada gösterilen bakıcı ve klinikler |
| `GET /providers/top-rated` | `vw_top_rated` ile puan sıralaması |
| `GET /posts` | Silinmemiş topluluk gönderileri |
| `POST /posts` | Yeni gönderi (`user_id`, `title`, `body`) |
| `PUT /posts/{id}` | Başlık ve içerik güncelleme (`title`, `body`) |
| `DELETE /posts/{id}` | Soft delete (`is_deleted = 1`) |
| `POST /reviews` | `sp_add_review` ile değerlendirme (`booking_id`, `reviewer_id`, `rating`, `comment`) |

Arayüzde harita üzerinde sağlayıcılar listelenir; gönderiler listelenir, eklenir, güncellenir ve silinir.

## Spatial Index Ölçümü

1.000.000 sahte adres ve 20 merkez noktasının ortalaması (betik: `benchmarks/01_spatial_benchmark.sql`, ayrı bir `pati_bench` veritabanı kurar; `sqlcmd` ile `-I` seçeneğiyle çalıştırın).

| Yarıçap | İndeksiz (ms) | İndeksli (ms) | Hızlanma |
| --- | --- | --- | --- |
| 1 km | 896,7 | 5,9 | 152 kat |
| 2 km | 901,5 | 13,6 | 66 kat |
| 5 km | 917,6 | 46,3 | 20 kat |
| 10 km | 910,7 | 148,9 | 6 kat |

Ölçümler test ortamına aittir; 14 adreslik örnek veride belirgin bir fark beklenmez.

## Katkı Kuralları

- Her üye yalnızca kendi sorumlu olduğu dosyaları değiştirir. Ortak dosyalarda (README, şema sözleşmesi, ER diyagramı) değişiklik önce ekibe haber verilir.
- Yüklenen her betik, boş bir veritabanında kurulum sırasıyla hatasız çalıştırılarak test edilmiş olmalıdır.
- Çalışmaya başlamadan önce `git pull` yapılır, her gün en az bir kez `git push` yapılır.
- Dosya sahipliği çakışmayı engellediği için çalışmalar doğrudan `main` dalında yürütülür.
- Commit mesajları kişi etiketiyle başlar: `[B]` Büşra, `[İ]` İkra, `[N]` Nurşin. Örnek: `[İ] bookings tablosu eklendi`
- Geçici test dosyaları (`gecici_*.sql`), parolalar ve `.env` dosyaları depoya eklenmez.
- Sözleşmedeki bir ismin değişmesi için önce ekipte onay alınır, ardından sözleşme güncellenir.
- Tasarım özgündür; hazır şema, geçmiş yıl projesi veya internetten alınmış içerik kullanılmaz.

### İsimlendirme kuralları
- Tablo ve sütun adları **İngilizce** ve `snake_case` olur (örn. `health_records`, `created_at`)
- Tablo adları çoğul, birincil anahtar `id`, yabancı anahtar `<tablo_tekil>_id` (örn. `user_id`)
- SQL nesne önekleri: `sp_` (procedure), `fn_` (function), `trg_` (trigger), `vw_` (view), `ix_` (index)
- Konum sütunları `geography`, SRID 4326, nokta oluştururken sıra **enlem, boylam**

### Geliştirme ortamı

İlk kurulumda Git kimliğinizi tanımlayın:

```bash
git config --global user.name "github-kullanici-adiniz"
git config --global user.email "github-hesabinizdaki-eposta"
git config --global pull.rebase false
```

Günlük çalışma akışı:

```bash
git pull                                      # Son değişiklikleri al
git add sql/03_care_booking.sql               # Yalnızca kendi dosyanı ekle
git commit -m "[İ] bookings tablosu eklendi"
git push                                      # GitHub'a gönder
```

`git push` reddedilirse önce `git pull`, ardından tekrar `git push` çalıştırın. `git push -f` (zorla gönderme) kullanılmaz.

## Ekip

| Üye | Modüller | Ek sorumluluk |
| --- | --- | --- |
| **Büşra** | Kullanıcı ve Konum + Pazaryeri | Spatial index ve benchmark, `07_roles.sql`, repo bakımı |
| **İkra** | Evcil Hayvan + Bakım Hizmeti ve Rezervasyon | Normalizasyon ve veri sözlüğü |
| **Nurşin** | Topluluk | ER diyagramı, Web API, harita sayfası |

**Ortak işler:** ER diyagramını Nurşin çizer, tablo yapısı için herkes kendi modülünün bilgisini verir ve çıkan diyagramı birlikte onaylarız. Şema sözleşmesi üçümüzle birlikte hazırlanır. Her üye kendi modülünün tablolarını, örnek verisini ve en az 3 JOIN + 1 alt sorgusunu yazar. Rapor ve sunum ortaktır: herkes kendi modülünün bölümünü `docs/reports/` altında yazar, son gün birleştirilir ve prova yapılır.

## Teslim

Resmî teslim tarihi: **27 Aralık 2026**

## Ödev Gereksinimleri Karşılama Tablosu

| Gereksinim | Durum | Nerede? |
| --- | --- | --- |
| E-R diyagramı | ✅ | Rapor Bölüm 3.1, `docs/er-diagram.md` |
| Normalizasyon (3NF / BCNF) | ✅ | `docs/normalization.md`, Rapor Bölüm 5 |
| Veri sözlüğü | ✅ | `docs/data-dictionary.md` |
| CREATE (tablo, kısıtlar) | ✅ | `sql/01_core.sql` ... `sql/05_shop.sql` |
| INSERT | ✅ | `sql/seed/` |
| UPDATE / DELETE | ✅ | `sql/queries/` |
| SELECT (JOIN) | ✅ | `sql/queries/` |
| Alt sorgu (subquery) | ✅ | `sql/queries/` |
| View | ✅ | `sql/06_advanced_*.sql` |
| Function | ✅ | `sql/06_advanced_*.sql` |
| Stored procedure | ✅ | `sql/06_advanced_*.sql` |
| Trigger | ✅ | `sql/06_advanced_*.sql` |
| Transaction (COMMIT / ROLLBACK) | ✅ | `sp_place_order`, `sp_create_booking`, `sp_add_review`; `sql/queries/*rollback_test.sql` |
| Index ve spatial index | ✅ | `sql/01_core.sql` ... `sql/06_advanced_busra.sql` |
| Yetkilendirme (rol / izin) | ✅ | `sql/07_roles.sql` |
| Spatial index benchmark | ✅ | `benchmarks/` |
| Web API | ✅ | `api/` |
| Harita sayfası | ✅ | `frontend/` |
| Rapor | ✅ | `docs/reports/` |
| Ek: puan ve sıralama _(opsiyonel)_ | 🟡 | `vw_top_rated` (ağırlıklı skor yok) |

## Puan ve Sıralama

`trg_update_avg_rating` sağlayıcının `avg_rating` ve `review_count` alanlarını güncel tutar. `vw_top_rated` sağlayıcıları ortalama puana, eşitlikte değerlendirme sayısına göre `RANK()` ile sıralar.

**Geliştirme fikirleri (henüz uygulanmadı):** ağırlıklı ortalama skoru, konum ve puanı birlikte kullanan sorgular, sağlayıcı türü bazında ilk 5.

## Bilinen Sınırlılıklar

- Elazığ sınır kontrolü kaba bir dikdörtgendir, gerçek il sınırı değildir. İlçe bilgisinin koordinatla uyumu denetlenmez.
- "Yakındaki yerler" müsaitliği haftalık programa göre belirler, mevcut rezervasyonları dikkate almaz.
- Stok trigger'ları sipariş kalemi güncelleme ve silmeyi kapsamaz; sipariş silinmeden önce iptal edilmelidir.
- Bir yoruma verilen yanıtın aynı gönderiye ait olması veritabanında zorlanmaz.
- Uygulama rolü mevcut kullanıcının rolünü değiştiremez, ancak `users` tablosuna ekleme yetkisi olduğu için admin rolüyle yeni kayıt açabilir. Ürün fiyatı ve stoğunu da güncelleyebilir.
- Benchmark sahte ve düzgün dağılmış veriyle yapılmıştır.

## Teknoloji

| Katman | Seçim |
| --- | --- |
| Veritabanı | Microsoft SQL Server 2022 (T-SQL) |
| Web API | Node.js (Express) + `mssql` paketi |
| Harita sayfası | Leaflet + OpenStreetMap (ücretsiz, API anahtarı gerektirmez) |

## Güvenlik ve Gizlilik Notları

- Parolalar düz metin saklanmaz, hash'lenir
- Konum ve telefon gibi kişisel veriler KVKK kapsamında ele alınır
- Soft delete (`is_deleted`) ve `created_at` / `updated_at` alanları kullanılır
- API, veritabanına `sa` ile değil, `07_roles.sql` içinde tanımlanan kısıtlı yetkili bir kullanıcıyla bağlanır
- Parolalar ve bağlantı bilgileri `.env` dosyasında tutulur, `.gitignore` ile repodan hariç tutulur
