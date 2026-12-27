/* =====================================================================
   seed/02_seed_pets_care.sql
   Modül    : Evcil Hayvan & Bakım Hizmeti ve Rezervasyon
   Sorumlu  : İkra
   Önkoşul  : 01_core.sql, 02_pets.sql, 03_care_booking.sql ve
              seed/01_seed_core.sql çalıştırılmış olmalı
   Not      : Veriler trigger'lar (06 dosyaları) yüklenmeden önce eklenir.
              ID'ler hardcode edilmez, email/name üzerinden JOIN ile alınır.
   ===================================================================== */
USE pati_db;
GO

/* ---------- 1. species (Hayvan türleri) ---------- */
INSERT INTO species (name) VALUES
    (N'Köpek'),
    (N'Kedi'),
    (N'Kuş');

/* ---------- 2. breeds (Irklar) ---------- */
INSERT INTO breeds (species_id, name)
SELECT s.id, v.name
FROM (VALUES
    (N'Köpek', N'Golden Retriever'),
    (N'Köpek', N'Poodle'),
    (N'Köpek', N'Alman Çoban Köpeği'),
    (N'Kedi',  N'British Shorthair'),
    (N'Kedi',  N'Tekir'),
    (N'Kedi',  N'Scottish Fold'),
    (N'Kuş',   N'Muhabbet Kuşu')
) AS v (species_name, name)
JOIN species s ON s.name = v.species_name;

/* ---------- 3. pets (6 evcil hayvan, 4 sahibe dağıtılmış) ---------- */
INSERT INTO pets (owner_id, breed_id, name, birth_date, gender, weight_kg, is_neutered, notes)
SELECT u.id, b.id, v.name, v.birth_date, v.gender, v.weight_kg, v.is_neutered, v.notes
FROM (VALUES
    (N'ayse.demir@patiizi.example',  N'Golden Retriever',  N'Tarçın',  '2022-05-14', N'male',   28.50, 1, N'Çok oyuncu, yabancı köpeklerle iyi anlaşır.'),
    (N'ayse.demir@patiizi.example',  N'Tekir',             N'Pamuk',   '2024-02-10', N'female',  3.80, 1, N'Kuru mama tercih ediyor.'),
    (N'mehmet.kaya@patiizi.example', N'British Shorthair', N'Duman',   '2023-08-22', N'male',    4.50, 1, N'Sakin yapılı, tırnak kesiminden hoşlanmaz.'),
    (N'mehmet.kaya@patiizi.example', N'Muhabbet Kuşu',     N'Maviş',   '2025-01-05', N'unknown', 0.04, 0, N'Sabahları çok öter.'),
    (N'elif.yildiz@patiizi.example', N'Poodle',            N'Lulu',    '2023-11-30', N'female',  6.20, 0, N'Hipoalerjenik, düzenli tüy bakımı gerekir.'),
    (N'can.aydin@patiizi.example',   N'Alman Çoban Köpeği',N'Baron',   '2021-04-18', N'male',   34.00, 1, N'Eğitimli, uzun yürüyüşleri sever.')
) AS v (owner_email, breed_name, name, birth_date, gender, weight_kg, is_neutered, notes)
JOIN users  u ON u.email = v.owner_email
JOIN breeds b ON b.name  = v.breed_name;

/* ---------- 4. vaccinations (Aşı kayıtları) ---------- */
INSERT INTO vaccinations (pet_id, vaccine_name, administered_date, next_due_date, vet_name)
SELECT p.id, v.vaccine_name, v.administered_date, v.next_due_date, v.vet_name
FROM (VALUES
    (N'Tarçın', N'Kuduz Aşısı',     '2026-01-15T10:00:00', '2027-01-15T10:00:00', N'Murat Eren'),
    (N'Tarçın', N'Karma Aşı',       '2026-06-20T11:30:00', '2027-06-20T11:30:00', N'Murat Eren'),
    (N'Pamuk',  N'Kuduz Aşısı',     '2026-03-10T14:00:00', '2027-03-10T14:00:00', N'Deniz Acar'),
    (N'Duman',  N'İç-Dış Parazit',  '2026-10-05T15:30:00', '2027-01-05T15:30:00', N'Deniz Acar'),
    (N'Lulu',   N'Karma Aşı',       '2026-04-12T09:45:00', '2027-04-12T09:45:00', N'Gül Tunç'),
    (N'Baron',  N'Kuduz Aşısı',     '2026-02-28T13:15:00', '2027-02-28T13:15:00', N'Okan Bulut')
) AS v (pet_name, vaccine_name, administered_date, next_due_date, vet_name)
JOIN pets p ON p.name = v.pet_name;

/* ---------- 5. health_records (Sağlık kayıtları) ---------- */
INSERT INTO health_records (pet_id, visit_date, diagnosis, treatment, notes)
SELECT p.id, v.visit_date, v.diagnosis, v.treatment, v.notes
FROM (VALUES
    (N'Tarçın', '2026-09-12T11:00:00', N'Hafif kulak enfeksiyonu', N'Antibiyotikli kulak damlası (7 gün)', N'Kontrolde tamamen iyileşti.'),
    (N'Duman',  '2026-10-05T15:00:00', N'Rutin kontrol',           N'İç-dış parazit uygulaması yapıldı', N'Kilosu ideal aralıkta.'),
    (N'Lulu',   '2026-11-14T16:30:00', N'Tüy dökülmesi',           N'Vitamin takviyesi önerildi',        N'Mevsimsel geçiş.'),
    (N'Baron',  '2026-08-03T10:30:00', N'Pati kesilmesi',          N'Pansuman ve lokal krem',            N'3 gün bandajlı kaldı.')
) AS v (pet_name, visit_date, diagnosis, treatment, notes)
JOIN pets p ON p.name = v.pet_name;

/* ---------- 6. providers (10 sağlayıcı: 6 bakıcı, 4 veteriner/klinik) ---------- */
INSERT INTO providers (user_id, address_id, business_name, provider_type, bio)
SELECT u.id, a.id, v.business_name, v.provider_type, v.bio
FROM (VALUES
    (N'zeynep.arslan@patiizi.example', N'Zeynep Evcil Hayvan Bakımı', N'sitter', N'5 yıldır köpek yürüyüşü ve ev ziyaretleri yapıyorum.'),
    (N'burak.celik@patiizi.example',   N'Burak Pati Pansiyon',        N'sitter', N'Bahçeli evde günlük ve yatılı bakım hizmeti.'),
    (N'selin.korkmaz@patiizi.example', N'Selin Kedi & Köpek Bakımı',  N'sitter', N'Özellikle yavru kedi ve yaşlı köpek bakımında deneyimliyim.'),
    (N'ahmet.sahin@patiizi.example',   N'Ahmet Güvenli Yürüyüş',      N'sitter', N'Merkez park çevresinde enerjik köpek yürüyüşleri.'),
    (N'fatma.ozturk@patiizi.example',  N'Sivrice Pati Evi',           N'sitter', N'Hazar Gölü yakınında sakin ve doğal ortamda bakım.'),
    (N'hasan.polat@patiizi.example',   N'Kovancılar Evcil Bakım',     N'sitter', N'İlçe içi ev ziyaretleri ve beslenme desteği.'),
    (N'murat.eren@patiizi.example',    N'Harput Veteriner Kliniği',   N'clinic', N'Aşı, cerrahi müdahale ve 7/24 acil muayene.'),
    (N'deniz.acar@patiizi.example',    N'Elazığ Pati Vet',            N'vet',    N'Kedi ve köpek iç hastalıkları, diş bakımı ve check-up.'),
    (N'gul.tunc@patiizi.example',      N'Palu Veteriner Polikliniği', N'clinic', N'Genel muayene, aşılama ve laboratuvar hizmetleri.'),
    (N'okan.bulut@patiizi.example',    N'Ağın Doğa Veteriner',        N'vet',    N'Rutin kontroller, mikroçip ve parazit uygulamaları.')
) AS v (email, business_name, provider_type, bio)
JOIN users     u ON u.email = v.email
JOIN addresses a ON a.user_id = u.id;

/* ---------- 7. services (Sunulan hizmetler) ---------- */
INSERT INTO services (provider_id, title, description, price, duration_minutes)
SELECT pr.id, v.title, v.description, v.price, v.duration_minutes
FROM (VALUES
    (N'Zeynep Evcil Hayvan Bakımı', N'Köpek Yürüyüşü (1 Saat)',  N'Günlük yürüyüş ve oyun saati',             150.00,  60),
    (N'Zeynep Evcil Hayvan Bakımı', N'Evde Kedi Bakımı',         N'Mama, su ve kum temizliği',                120.00,  45),
    (N'Burak Pati Pansiyon',        N'Günlük Bakım',             N'Sabah-akşam bahçeli evde misafirlik',      350.00, 480),
    (N'Selin Kedi & Köpek Bakımı',  N'Kedi Ziyareti',            N'Günde 1 kez ev ziyareti ve oyun',          130.00,  45),
    (N'Ahmet Güvenli Yürüyüş',      N'Uzun Köpek Yürüyüşü',      N'Büyük ırklar için 90 dk yürüyüş',          200.00,  90),
    (N'Sivrice Pati Evi',           N'Hafta Sonu Bakımı',        N'Sakin ortamda tam gün bakım',              400.00, 720),
    (N'Kovancılar Evcil Bakım',     N'Evde Besleme Hizmeti',     N'Mama ve su yenileme',                      100.00,  30),
    (N'Harput Veteriner Kliniği',   N'Genel Muayene',            N'Kapsamlı fiziksel kontrol',                450.00,  30),
    (N'Harput Veteriner Kliniği',   N'Aşı Uygulaması',           N'Kuduz veya karma aşı (ilaç dahil)',        600.00,  20),
    (N'Elazığ Pati Vet',            N'Genel Muayene',            N'Check-up ve danışmanlık',                  400.00,  30),
    (N'Elazığ Pati Vet',            N'Diş Taşı Temizliği',       N'Anestezisiz veya hafif sedasyonlu bakım',  950.00,  60),
    (N'Palu Veteriner Polikliniği', N'Karma Aşı Uygulaması',     N'Uygulama ve aşı karnesi kaydı',            550.00,  20),
    (N'Ağın Doğa Veteriner',        N'Mikroçip ve Kayıt',        N'Resmi mikroçip takılması ve kayıt',        500.00,  25)
) AS v (business_name, title, description, price, duration_minutes)
JOIN providers pr ON pr.business_name = v.business_name;

/* ---------- 8. availability (Müsaitlik aralıkları: 1=Pzt .. 7=Paz) ---------- */
INSERT INTO availability (provider_id, day_of_week, start_time, end_time)
SELECT pr.id, v.day_of_week, v.start_time, v.end_time
FROM (VALUES
    (N'Zeynep Evcil Hayvan Bakımı', 1, '09:00', '18:00'),
    (N'Zeynep Evcil Hayvan Bakımı', 3, '09:00', '18:00'),
    (N'Zeynep Evcil Hayvan Bakımı', 5, '09:00', '18:00'),
    (N'Burak Pati Pansiyon',        1, '08:00', '20:00'),
    (N'Burak Pati Pansiyon',        6, '09:00', '19:00'),
    (N'Selin Kedi & Köpek Bakımı',  2, '10:00', '17:00'),
    (N'Selin Kedi & Köpek Bakımı',  4, '10:00', '17:00'),
    (N'Ahmet Güvenli Yürüyüş',      1, '07:00', '12:00'),
    (N'Ahmet Güvenli Yürüyüş',      5, '16:00', '20:00'),
    (N'Harput Veteriner Kliniği',   1, '08:30', '19:00'),
    (N'Harput Veteriner Kliniği',   2, '08:30', '19:00'),
    (N'Harput Veteriner Kliniği',   3, '08:30', '19:00'),
    (N'Harput Veteriner Kliniği',   4, '08:30', '19:00'),
    (N'Harput Veteriner Kliniği',   5, '08:30', '19:00'),
    (N'Elazığ Pati Vet',            1, '09:00', '18:00'),
    (N'Elazığ Pati Vet',            3, '09:00', '18:00'),
    (N'Elazığ Pati Vet',            6, '10:00', '16:00')
) AS v (business_name, day_of_week, start_time, end_time)
JOIN providers pr ON pr.business_name = v.business_name;

/* ---------- 9. bookings (Rezervasyonlar) ---------- */
INSERT INTO bookings (user_id, pet_id, service_id, start_time, end_time, total_price, status, payment_status)
SELECT u.id, p.id, s.id, v.start_time, v.end_time, s.price, v.status, v.payment_status
FROM (VALUES
    (1, N'ayse.demir@patiizi.example',  N'Tarçın', N'Zeynep Evcil Hayvan Bakımı', N'Köpek Yürüyüşü (1 Saat)', '2026-11-20T10:00:00', '2026-11-20T11:00:00', N'completed', N'paid'),
    (6, N'ayse.demir@patiizi.example',  N'Pamuk',  N'Elazığ Pati Vet',            N'Genel Muayene',           '2026-11-25T14:00:00', '2026-11-25T14:30:00', N'completed', N'paid'),
    (2, N'mehmet.kaya@patiizi.example', N'Duman',  N'Selin Kedi & Köpek Bakımı',  N'Kedi Ziyareti',           '2026-12-02T11:00:00', '2026-12-02T11:45:00', N'completed', N'paid'),
    (5, N'elif.yildiz@patiizi.example', N'Lulu',   N'Harput Veteriner Kliniği',   N'Aşı Uygulaması',          '2026-12-18T10:30:00', '2026-12-18T10:50:00', N'confirmed', N'paid'),
    (3, N'can.aydin@patiizi.example',   N'Baron',  N'Ahmet Güvenli Yürüyüş',      N'Uzun Köpek Yürüyüşü',     '2026-12-19T16:00:00', '2026-12-19T17:30:00', N'pending',   N'unpaid'),
    (4, N'mehmet.kaya@patiizi.example', N'Duman',  N'Harput Veteriner Kliniği',   N'Genel Muayene',           '2026-12-10T09:00:00', '2026-12-10T09:30:00', N'cancelled', N'refunded')
) AS v (seq, email, pet_name, business_name, service_title, start_time, end_time, status, payment_status)
JOIN users     u  ON u.email = v.email
JOIN pets      p  ON p.name  = v.pet_name AND p.owner_id = u.id
JOIN providers pr ON pr.business_name = v.business_name
JOIN services  s  ON s.provider_id = pr.id AND s.title = v.service_title
ORDER BY v.seq; -- booking_id sırasını her kurulumda sabit tutar
GO

/* ----------kontrol ---------- */
SELECT (SELECT COUNT(*) FROM species)        AS species,
       (SELECT COUNT(*) FROM breeds)         AS breeds,
       (SELECT COUNT(*) FROM pets)           AS pets,
       (SELECT COUNT(*) FROM vaccinations)   AS vaccinations,
       (SELECT COUNT(*) FROM health_records) AS health_records,
       (SELECT COUNT(*) FROM providers)      AS providers,
       (SELECT COUNT(*) FROM services)       AS services,
       (SELECT COUNT(*) FROM availability)   AS availability,
       (SELECT COUNT(*) FROM bookings)       AS bookings;
GO