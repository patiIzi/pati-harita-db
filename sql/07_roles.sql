/* =====================================================================
   07_roles.sql   |   Sorumlu: Büşra
   Roller ve izinler (en az yetki ilkesi)

   Kurulum sırası: 8 (06_advanced_*.sql dosyalarından SONRA çalıştırılır).
   Tekrar çalıştırılabilir: roller ve kullanıcılar zaten varsa yeniden
   oluşturulmaz.

   NOT: Bu dosyada PAROLA YOKTUR. API'nin kullanacağı login, her üyenin
   kendi bilgisayarında, repoya yazmadan elle oluşturulur (0. bölüm).
   ===================================================================== */

USE pati_db;
GO

/* ---------- 0. API login'i (master veritabanında, elle, parola repoya yazılmaz)

   USE master;
   CREATE LOGIN pati_api WITH PASSWORD = '<guclu-parola>', CHECK_POLICY = ON;

   Parola .env dosyasında tutulur, .gitignore ile repodan hariç bırakılır.
   --------------------------------------------------------------------- */


/* ---------- 1. Veritabanı rolleri ----------
   Not: Bunlar SQL Server veritabanı rolleridir. Uygulamadaki `roles`
   tablosundan (owner, caregiver, veterinarian, admin) ayrıdır. */
IF DATABASE_PRINCIPAL_ID(N'role_pati_readonly') IS NULL CREATE ROLE role_pati_readonly;
IF DATABASE_PRINCIPAL_ID(N'role_pati_app')      IS NULL CREATE ROLE role_pati_app;
IF DATABASE_PRINCIPAL_ID(N'role_pati_admin')    IS NULL CREATE ROLE role_pati_admin;
GO


/* ---------- 2. İzinler (dbo şeması düzeyinde) ----------
   Şema düzeyinde verildiği için sonradan eklenen tablo, view ve
   procedure'ler için ayrıca izin yazmaya gerek kalmaz. */

-- Salt okunur: raporlama ve inceleme
GRANT SELECT ON SCHEMA::dbo TO role_pati_readonly;

-- API / uygulama: okuma, ekleme, güncelleme, procedure çalıştırma.
-- Silme yok: ana kayıtlar soft delete (is_deleted) ile kaldırılır.
GRANT SELECT, INSERT, UPDATE, EXECUTE ON SCHEMA::dbo TO role_pati_app;
DENY  DELETE ON SCHEMA::dbo TO role_pati_app;

-- Yönetici: kullanıcı, içerik, ürün ve stok yönetimi
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::dbo TO role_pati_admin;

-- Hassas sütun: salt okunur rol parola hash'ini okuyamaz.
-- Sütun düzeyindeki DENY, şema düzeyindeki GRANT SELECT'ten önceliklidir.
DENY SELECT ON dbo.users (password_hash) TO role_pati_readonly;

-- Uygulama rolü için daraltmalar:
-- kullanıcının rolünü değiştiremez, rol tanımlarına yazamaz.
DENY UPDATE ON dbo.users (role_id) TO role_pati_app;
DENY INSERT, UPDATE ON dbo.roles TO role_pati_app;
-- Sipariş ve kalemler yalnızca sp_place_order ile oluşturulur. Yordam ve
-- tabloların sahibi aynı (dbo) olduğu için ownership chaining ile çalışır.
DENY INSERT ON dbo.orders TO role_pati_app;
DENY UPDATE ON dbo.orders (address_id) TO role_pati_app;
DENY INSERT, UPDATE ON dbo.order_items TO role_pati_app;
GO


/* ---------- 3. API kullanıcısı ----------
   pati_api login'i 0. bölümdeki gibi oluşturulmuşsa buraya bağlanır. */
IF SUSER_ID(N'pati_api') IS NULL
    PRINT N'UYARI: pati_api login''i bulunamadı. 0. bölümdeki komutla oluşturup bu dosyayı tekrar çalıştırın.';
ELSE
BEGIN
    IF DATABASE_PRINCIPAL_ID(N'pati_api') IS NULL
        CREATE USER pati_api FOR LOGIN pati_api;

    IF IS_ROLEMEMBER(N'role_pati_app', N'pati_api') = 0
        ALTER ROLE role_pati_app ADD MEMBER pati_api;
END
GO


/* ---------- 4. Test kullanıcıları (login'siz, yalnızca izin denemesi için) ---------- */
IF DATABASE_PRINCIPAL_ID(N'test_readonly') IS NULL CREATE USER test_readonly WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'test_app')      IS NULL CREATE USER test_app      WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID(N'test_admin')    IS NULL CREATE USER test_admin    WITHOUT LOGIN;

IF IS_ROLEMEMBER(N'role_pati_readonly', N'test_readonly') = 0 ALTER ROLE role_pati_readonly ADD MEMBER test_readonly;
IF IS_ROLEMEMBER(N'role_pati_app',      N'test_app')      = 0 ALTER ROLE role_pati_app      ADD MEMBER test_app;
IF IS_ROLEMEMBER(N'role_pati_admin',    N'test_admin')    = 0 ALTER ROLE role_pati_admin    ADD MEMBER test_admin;
GO


/* ---------- 5. İzin testleri ----------
   Hiçbir test veriyi değiştirmez: INSERT, UPDATE ve DELETE'ler WHERE 1 = 0 ile
   yazılmıştır, izin kontrolü satır işlenmeden önce yapılır. T9'daki sipariş
   ROLLBACK ile geri alınır. */

-- T1. role_pati_readonly: SELECT çalışmalı
EXECUTE AS USER = N'test_readonly';
BEGIN TRY
    EXEC (N'SELECT COUNT(id) AS kullanici_sayisi FROM dbo.users;');
    PRINT N'T1 readonly SELECT : İZİN VERİLDİ (beklenen)';
END TRY
BEGIN CATCH
    PRINT N'T1 readonly SELECT : REDDEDİLDİ (beklenmeyen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

-- T2. role_pati_readonly: INSERT reddedilmeli
EXECUTE AS USER = N'test_readonly';
BEGIN TRY
    EXEC (N'INSERT INTO dbo.roles (name) SELECT N''x'' WHERE 1 = 0;');
    PRINT N'T2 readonly INSERT : İZİN VERİLDİ (beklenmeyen)';
END TRY
BEGIN CATCH
    PRINT N'T2 readonly INSERT : REDDEDİLDİ (beklenen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

-- T3. role_pati_app: INSERT çalışmalı
EXECUTE AS USER = N'test_app';
BEGIN TRY
    EXEC (N'INSERT INTO dbo.product_categories (name) SELECT N''x'' WHERE 1 = 0;');
    PRINT N'T3 app INSERT      : İZİN VERİLDİ (beklenen)';
END TRY
BEGIN CATCH
    PRINT N'T3 app INSERT      : REDDEDİLDİ (beklenmeyen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

-- T4. role_pati_app: DELETE reddedilmeli
EXECUTE AS USER = N'test_app';
BEGIN TRY
    EXEC (N'DELETE FROM dbo.orders WHERE 1 = 0;');
    PRINT N'T4 app DELETE      : İZİN VERİLDİ (beklenmeyen)';
END TRY
BEGIN CATCH
    PRINT N'T4 app DELETE      : REDDEDİLDİ (beklenen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

-- T5. role_pati_admin: DELETE çalışmalı
EXECUTE AS USER = N'test_admin';
BEGIN TRY
    EXEC (N'DELETE FROM dbo.orders WHERE 1 = 0;');
    PRINT N'T5 admin DELETE    : İZİN VERİLDİ (beklenen)';
END TRY
BEGIN CATCH
    PRINT N'T5 admin DELETE    : REDDEDİLDİ (beklenmeyen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO


-- T6. role_pati_readonly: password_hash okunamamalı
--     230 = sütun izni reddi. Başka bir hata testi geçmiş saymaz.
EXECUTE AS USER = N'test_readonly';
BEGIN TRY
    EXEC (N'SELECT password_hash FROM dbo.users WHERE 1 = 0;');
    PRINT N'T6 readonly HASH   : İZİN VERİLDİ (beklenmeyen)';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 230
        PRINT N'T6 readonly HASH   : REDDEDİLDİ (beklenen) - ' + ERROR_MESSAGE();
    ELSE
        PRINT N'T6 readonly HASH   : BAŞKA HATA (beklenmeyen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO


-- T7. role_pati_app: kullanıcının rolünü değiştirememeli
EXECUTE AS USER = N'test_app';
BEGIN TRY
    EXEC (N'UPDATE dbo.users SET role_id = role_id WHERE 1 = 0;');
    PRINT N'T7 app role_id     : İZİN VERİLDİ (beklenmeyen)';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 230
        PRINT N'T7 app role_id     : REDDEDİLDİ (beklenen) - ' + ERROR_MESSAGE();
    ELSE
        PRINT N'T7 app role_id     : BAŞKA HATA (beklenmeyen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

-- T8. role_pati_app: sipariş kalemini doğrudan ekleyememeli
EXECUTE AS USER = N'test_app';
BEGIN TRY
    EXEC (N'INSERT INTO dbo.order_items (order_id, product_id, quantity, unit_price)
            SELECT 1, 1, 1, 1 WHERE 1 = 0;');
    PRINT N'T8 app kalem ekle  : İZİN VERİLDİ (beklenmeyen)';
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 229
        PRINT N'T8 app kalem ekle  : REDDEDİLDİ (beklenen) - ' + ERROR_MESSAGE();
    ELSE
        PRINT N'T8 app kalem ekle  : BAŞKA HATA (beklenmeyen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO

-- T9. role_pati_app: sp_place_order ile sipariş verebilmeli (geri alınır)
DECLARE @uid INT = (SELECT id FROM users WHERE email = N'can.aydin@patiizi.example');
DECLARE @aid INT = (SELECT TOP (1) id FROM addresses WHERE user_id = @uid);
DECLARE @pid INT = (SELECT id FROM products WHERE name = N'Ödül Maması (Köpek)');
DECLARE @items NVARCHAR(MAX) = CONCAT(N'[{"product_id":', @pid, N',"quantity":1}]');
DECLARE @oid INT;
EXECUTE AS USER = N'test_app';
BEGIN TRY
    BEGIN TRANSACTION;
        EXEC dbo.sp_place_order @user_id = @uid, @address_id = @aid,
             @items_json = @items, @order_id = @oid OUTPUT;
    ROLLBACK TRANSACTION;
    PRINT N'T9 app sp_place_order : İZİN VERİLDİ (beklenen)';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    PRINT N'T9 app sp_place_order : HATA (beklenmeyen) - ' + ERROR_MESSAGE();
END CATCH;
REVERT;
GO


/* ---------- 6. Rol üyeliği özeti ---------- */
SELECT r.name AS rol, m.name AS uye
FROM sys.database_role_members rm
JOIN sys.database_principals r ON r.principal_id = rm.role_principal_id
JOIN sys.database_principals m ON m.principal_id = rm.member_principal_id
WHERE r.name LIKE N'role_pati_%'
ORDER BY r.name, m.name;
GO


/* ---------- İsteğe bağlı temizlik (test kullanıcılarını kaldırır) ----------
   ALTER ROLE role_pati_readonly DROP MEMBER test_readonly;
   ALTER ROLE role_pati_app      DROP MEMBER test_app;
   ALTER ROLE role_pati_admin    DROP MEMBER test_admin;
   DROP USER test_readonly;
   DROP USER test_app;
   DROP USER test_admin;
   --------------------------------------------------------------------- */
