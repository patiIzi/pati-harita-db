/* =====================================================================
   seed/01_seed_core.sql
   Sorumlu : Büşra
   Önkoşul : 01_core.sql çalıştırılmış olmalı (boş tablolara yüklenir)
   Not     : Tüm isimler, e-postalar ve telefonlar uydurmadır.
             Koordinatlar yaklaşıktır, Google Maps'te doğrulanmalıdır.
             Parola hash'i yalnızca demo içindir; API gerçek kayıtta
             salt'lı bir algoritma (örn. bcrypt) kullanacaktır.
   ===================================================================== */
USE pati_db;
GO

/* ---------- roles ---------- */
INSERT INTO roles (name, description) VALUES
    (N'owner',        N'Evcil hayvan sahibi'),
    (N'caregiver',    N'Bakıcı'),
    (N'veterinarian', N'Veteriner / klinik'),
    (N'admin',        N'Yönetici');

/* ---------- districts ---------- */
INSERT INTO districts (name) VALUES
    (N'Merkez'), (N'Ağın'), (N'Alacakaya'), (N'Arıcak'), (N'Baskil'), (N'Karakoçan'),
    (N'Keban'), (N'Kovancılar'), (N'Maden'), (N'Palu'), (N'Sivrice');

/* ---------- users (15 kişi: 1 admin, 4 sahip, 6 bakıcı, 4 veteriner) ---------- */
INSERT INTO users (role_id, full_name, email, password_hash, phone)
SELECT r.id,
       v.full_name,
       v.email,
       CONVERT(NVARCHAR(255), HASHBYTES('SHA2_256', N'Test1234!'), 2),
       v.phone
FROM (VALUES
    (N'admin',        N'Yönetici Hesap',  N'admin@patiizi.example',    N'0500 000 00 00'),
    (N'owner',        N'Ayşe Demir',      N'ayse.demir@patiizi.example',  N'0500 000 00 01'),
    (N'owner',        N'Mehmet Kaya',     N'mehmet.kaya@patiizi.example', N'0500 000 00 02'),
    (N'owner',        N'Elif Yıldız',     N'elif.yildiz@patiizi.example', N'0500 000 00 03'),
    (N'owner',        N'Can Aydın',       N'can.aydin@patiizi.example',   N'0500 000 00 04'),
    (N'caregiver',    N'Zeynep Arslan',   N'zeynep.arslan@patiizi.example', N'0500 000 00 11'),
    (N'caregiver',    N'Burak Çelik',     N'burak.celik@patiizi.example',   N'0500 000 00 12'),
    (N'caregiver',    N'Selin Korkmaz',   N'selin.korkmaz@patiizi.example', N'0500 000 00 13'),
    (N'caregiver',    N'Ahmet Şahin',     N'ahmet.sahin@patiizi.example',   N'0500 000 00 14'),
    (N'caregiver',    N'Fatma Öztürk',    N'fatma.ozturk@patiizi.example',  N'0500 000 00 15'),
    (N'caregiver',    N'Hasan Polat',     N'hasan.polat@patiizi.example',   N'0500 000 00 16'),
    (N'veterinarian', N'Murat Eren',      N'murat.eren@patiizi.example',    N'0500 000 00 21'),
    (N'veterinarian', N'Deniz Acar',      N'deniz.acar@patiizi.example',    N'0500 000 00 22'),
    (N'veterinarian', N'Gül Tunç',        N'gul.tunc@patiizi.example',      N'0500 000 00 23'),
    (N'veterinarian', N'Okan Bulut',      N'okan.bulut@patiizi.example',    N'0500 000 00 24')
) AS v (role_name, full_name, email, phone)
JOIN roles r ON r.name = v.role_name;

/* ---------- addresses (sağlayıcı adresleri harita demosuyla aynı noktalar) ---------- */
INSERT INTO addresses (user_id, district_id, title, address_line, location)
SELECT u.id,
       d.id,
       v.title,
       v.address_line,
       geography::Point(v.lat, v.lng, 4326)
FROM (VALUES
    -- sağlayıcılar
    (N'zeynep.arslan@patiizi.example', N'Merkez',     N'İş yeri', N'Örnek Sokak No:1',  38.6760, 39.2200),
    (N'burak.celik@patiizi.example',   N'Merkez',     N'İş yeri', N'Örnek Sokak No:2',  38.6702, 39.2301),
    (N'selin.korkmaz@patiizi.example', N'Merkez',     N'İş yeri', N'Örnek Sokak No:3',  38.6811, 39.2095),
    (N'ahmet.sahin@patiizi.example',   N'Merkez',     N'İş yeri', N'Örnek Sokak No:4',  38.6850, 39.2350),
    (N'fatma.ozturk@patiizi.example',  N'Sivrice',    N'İş yeri', N'Örnek Sokak No:5',  38.4486, 39.3086),
    (N'hasan.polat@patiizi.example',   N'Kovancılar', N'İş yeri', N'Örnek Sokak No:6',  38.7194, 39.8603),
    (N'murat.eren@patiizi.example',    N'Merkez',     N'Klinik',  N'Örnek Cadde No:7',  38.6735, 39.2158),
    (N'deniz.acar@patiizi.example',    N'Merkez',     N'Klinik',  N'Örnek Cadde No:8',  38.6689, 39.2402),
    (N'gul.tunc@patiizi.example',      N'Palu',       N'Klinik',  N'Örnek Cadde No:9',  38.6908, 39.9306),
    (N'okan.bulut@patiizi.example',    N'Ağın',       N'Klinik',  N'Örnek Cadde No:10', 38.9425, 38.7158),
    -- hayvan sahipleri
    (N'ayse.demir@patiizi.example',    N'Merkez',     N'Ev',      N'Örnek Mahalle No:11', 38.6790, 39.2260),
    (N'mehmet.kaya@patiizi.example',   N'Merkez',     N'Ev',      N'Örnek Mahalle No:12', 38.6725, 39.2190),
    (N'elif.yildiz@patiizi.example',   N'Merkez',     N'Ev',      N'Örnek Mahalle No:13', 38.6830, 39.2300),
    (N'can.aydin@patiizi.example',     N'Merkez',     N'Ev',      N'Örnek Mahalle No:14', 38.6660, 39.2250)
) AS v (email, district_name, title, address_line, lat, lng)
JOIN users     u ON u.email = v.email
JOIN districts d ON d.name  = v.district_name;
GO

/* ---------- hızlı kontrol (beklenen: roles 4, districts 11, users 15, addresses 14) ---------- */
SELECT (SELECT COUNT(*) FROM roles)     AS roles,
       (SELECT COUNT(*) FROM districts) AS districts,
       (SELECT COUNT(*) FROM users)     AS users,
       (SELECT COUNT(*) FROM addresses) AS addresses;

/* ---------- konum kontrolü: il merkezine en yakın 5 adres (km) ---------- */
DECLARE @here GEOGRAPHY = geography::Point(38.6748, 39.2232, 4326);
SELECT TOP (5)
       u.full_name,
       a.title,
       d.name AS district,
       CAST(a.location.STDistance(@here) / 1000.0 AS DECIMAL(6,2)) AS km
FROM addresses a
JOIN users     u ON u.id = a.user_id
JOIN districts d ON d.id = a.district_id
ORDER BY a.location.STDistance(@here);
GO
