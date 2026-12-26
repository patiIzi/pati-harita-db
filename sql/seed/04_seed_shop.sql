/* =====================================================================
   seed/04_seed_shop.sql
   Sorumlu : Büşra
   Önkoşul : 01_core.sql, 05_shop.sql ve seed/01_seed_core.sql çalıştırılmış olmalı
   Not     : Ürünler ve fiyatlar uydurmadır. Bu veri trigger'lar (06 dosyaları)
             yüklenmeden önce eklenir, bu yüzden stoklar sipariş kalemlerine
             göre düşmez, stok değerleri başlangıç değeridir.
   ===================================================================== */
USE pati_db;
GO

/* ---------- product_categories ---------- */
INSERT INTO product_categories (name) VALUES
    (N'Mama ve Ödül'),
    (N'Kaplar ve Su Pınarları'),
    (N'Tasma ve Gezdirme'),
    (N'Oyuncak'),
    (N'Bakım ve Hijyen'),
    (N'Yatak ve Taşıma');

/* ---------- products (15 ürün) ---------- */
INSERT INTO products (category_id, name, description, price, stock)
SELECT c.id, v.name, v.description, v.price, v.stock
FROM (VALUES
    (N'Mama ve Ödül',           N'Yetişkin Köpek Maması 3 kg', N'Tavuklu, tahılsız yetişkin köpek maması',  389.90, 40),
    (N'Mama ve Ödül',           N'Yavru Kedi Maması 1,5 kg',   N'Somonlu yavru kedi maması',                249.90, 55),
    (N'Mama ve Ödül',           N'Ödül Maması (Köpek)',        N'Eğitim için küçük boy ödül bisküvisi',      89.90, 80),
    (N'Mama ve Ödül',           N'Kuş Yemi 500 g',             N'Karışık tohumlu muhabbet kuşu yemi',        54.90, 60),
    (N'Kaplar ve Su Pınarları', N'Paslanmaz Mama Kabı',        N'Kaymaz tabanlı paslanmaz çelik kap',        79.90, 70),
    (N'Kaplar ve Su Pınarları', N'Otomatik Su Pınarı',         N'2 litre kapasiteli filtreli su pınarı',    349.00, 25),
    (N'Tasma ve Gezdirme',      N'Ayarlanabilir Tasma',        N'Orta boy, ayarlanabilir naylon tasma',     119.90, 45),
    (N'Tasma ve Gezdirme',      N'Gezdirme Kayışı',            N'1,5 metre dayanıklı gezdirme kayışı',       99.90, 50),
    (N'Oyuncak',                N'Peluş Kemik Oyuncak',        N'Sesli peluş kemik',                         59.90, 90),
    (N'Oyuncak',                N'Tırmalama Tahtası',          N'Karton kedi tırmalama tahtası',            159.90, 30),
    (N'Bakım ve Hijyen',        N'Kedi Kumu 10 L',             N'Topaklaşan, kokusuz kedi kumu',            179.90, 35),
    (N'Bakım ve Hijyen',        N'Tüy Tarağı',                 N'Uzun tüylü hayvanlar için tarak',           69.90, 65),
    (N'Bakım ve Hijyen',        N'Şampuan 250 ml',             N'Hassas ciltler için evcil hayvan şampuanı', 94.90, 48),
    (N'Yatak ve Taşıma',        N'Köpek Yatağı M',             N'Yıkanabilir orta boy köpek yatağı',        429.00, 20),
    (N'Yatak ve Taşıma',        N'Kedi Taşıma Çantası',        N'Havalandırmalı, sert gövdeli taşıma çantası', 299.90, 22)
) AS v (category_name, name, description, price, stock)
JOIN product_categories c ON c.name = v.category_name;

/* ---------- orders (6 sipariş, teslimat adresi sahibin "Ev" adresi) ---------- */
INSERT INTO orders (address_id, status, payment_status, order_date)
SELECT a.id, v.status, v.payment_status, v.order_date
FROM (VALUES
    (N'ayse.demir@patiizi.example',  N'delivered', N'paid',     '2026-11-03T10:15:00'),
    (N'mehmet.kaya@patiizi.example', N'shipped',   N'paid',     '2026-11-10T14:30:00'),
    (N'elif.yildiz@patiizi.example', N'confirmed', N'paid',     '2026-11-18T09:45:00'),
    (N'ayse.demir@patiizi.example',  N'cancelled', N'refunded', '2026-11-25T18:05:00'),
    (N'can.aydin@patiizi.example',   N'pending',   N'unpaid',   '2026-12-01T16:20:00'),
    (N'mehmet.kaya@patiizi.example', N'pending',   N'unpaid',   '2026-12-04T12:10:00')
) AS v (email, status, payment_status, order_date)
JOIN users     u ON u.email = v.email
JOIN addresses a ON a.user_id = u.id AND a.title = N'Ev';

/* ---------- order_items (birim fiyat, sipariş anındaki ürün fiyatından alınır) ---------- */
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.id, p.id, v.quantity, p.price
FROM (VALUES
    (N'ayse.demir@patiizi.example',  '2026-11-03T10:15:00', N'Yetişkin Köpek Maması 3 kg', 2),
    (N'ayse.demir@patiizi.example',  '2026-11-03T10:15:00', N'Paslanmaz Mama Kabı',        1),
    (N'mehmet.kaya@patiizi.example', '2026-11-10T14:30:00', N'Kedi Kumu 10 L',             2),
    (N'mehmet.kaya@patiizi.example', '2026-11-10T14:30:00', N'Tırmalama Tahtası',          1),
    (N'mehmet.kaya@patiizi.example', '2026-11-10T14:30:00', N'Yavru Kedi Maması 1,5 kg',   3),
    (N'elif.yildiz@patiizi.example', '2026-11-18T09:45:00', N'Ayarlanabilir Tasma',        1),
    (N'elif.yildiz@patiizi.example', '2026-11-18T09:45:00', N'Gezdirme Kayışı',            1),
    (N'ayse.demir@patiizi.example',  '2026-11-25T18:05:00', N'Şampuan 250 ml',             1),
    (N'can.aydin@patiizi.example',   '2026-12-01T16:20:00', N'Köpek Yatağı M',             1),
    (N'can.aydin@patiizi.example',   '2026-12-01T16:20:00', N'Peluş Kemik Oyuncak',        2),
    (N'mehmet.kaya@patiizi.example', '2026-12-04T12:10:00', N'Kedi Taşıma Çantası',        1),
    (N'mehmet.kaya@patiizi.example', '2026-12-04T12:10:00', N'Otomatik Su Pınarı',         1)
) AS v (email, order_date, product_name, quantity)
JOIN users     u ON u.email = v.email
JOIN addresses a ON a.user_id = u.id
JOIN orders    o ON o.address_id = a.id AND o.order_date = CAST(v.order_date AS DATETIME2(0))
JOIN products p ON p.name = v.product_name;
GO

/* ---------- hızlı kontrol (beklenen: categories 6, products 15, orders 6, items 12) ---------- */
SELECT (SELECT COUNT(*) FROM product_categories) AS categories,
       (SELECT COUNT(*) FROM products)           AS products,
       (SELECT COUNT(*) FROM orders)             AS orders,
       (SELECT COUNT(*) FROM order_items)        AS items;

/* ---------- sipariş toplamları (kalemlerden hesaplanır) ---------- */
SELECT o.id, u.full_name, o.status, o.payment_status,
       SUM(oi.quantity * oi.unit_price) AS total
FROM orders o
JOIN addresses   a  ON a.id = o.address_id
JOIN users       u  ON u.id = a.user_id
JOIN order_items oi ON oi.order_id = o.id
GROUP BY o.id, u.full_name, o.status, o.payment_status
ORDER BY o.id;
GO
