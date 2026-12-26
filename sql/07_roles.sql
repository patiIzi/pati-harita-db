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
-- Silme yok: kayıtlar soft delete (is_deleted) ile kaldırılır.
GRANT SELECT, INSERT, UPDATE, EXECUTE ON SCHEMA::dbo TO role_pati_app;
DENY  DELETE ON SCHEMA::dbo TO role_pati_app;

-- Yönetici: kullanıcı, içerik, ürün ve stok yönetimi
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::dbo TO role_pati_admin;

-- Hassas sütun: salt okunur rol parola hash'ini okuyamaz.
-- Sütun düzeyindeki DENY, şema düzeyindeki GRANT SELECT'ten önceliklidir.
DENY SELECT ON dbo.users (password_hash) TO role_pati_readonly;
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
   Hiçbir test veriyi değiştirmez: INSERT ve DELETE'ler WHERE 1 = 0 ile
   yazılmıştır, izin kontrolü satır işlenmeden önce yapılır. */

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
    EXEC (N'INSERT INTO dbo.roles (name) SELECT N''x'' WHERE 1 = 0;');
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


/* ---------- 6. Rol üyeliği özeti (rapor için) ---------- */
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
