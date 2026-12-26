/* =====================================================================
   01_core.sql
   Modül    : Kullanıcı ve Konum
   Sorumlu  : Büşra
   Tablolar : roles, users, districts, addresses
   Sıra     : 1 (diğer tüm modüller bu tablolara bağlanır)
   Önkoşul  : CREATE DATABASE pati_db COLLATE Turkish_CI_AS;
   Not      : Boş veritabanında çalıştırılır. Spatial index bilinçli olarak
              burada yok, benchmark için 06_advanced_busra.sql içinde
              öncesi/sonrası ölçülecek.
   ===================================================================== */
USE pati_db;
GO

/* ---------- roles ---------- */
CREATE TABLE roles (
    id          INT IDENTITY(1,1) NOT NULL,
    name        NVARCHAR(30)  NOT NULL,
    description NVARCHAR(100) NULL,
    CONSTRAINT pk_roles      PRIMARY KEY (id),
    CONSTRAINT uq_roles_name UNIQUE (name)
);
GO

/* ---------- users ---------- */
CREATE TABLE users (
    id            INT IDENTITY(1,1) NOT NULL,
    role_id       INT           NOT NULL,
    full_name     NVARCHAR(100) NOT NULL,
    email         NVARCHAR(150) NOT NULL,
    password_hash NVARCHAR(255) NOT NULL,   -- parola asla düz metin saklanmaz
    phone         NVARCHAR(20)  NULL,
    is_deleted    BIT           NOT NULL CONSTRAINT df_users_is_deleted DEFAULT 0,
    created_at    DATETIME2(0)  NOT NULL CONSTRAINT df_users_created_at DEFAULT SYSDATETIME(),
    updated_at    DATETIME2(0)  NOT NULL CONSTRAINT df_users_updated_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_users       PRIMARY KEY (id),
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT fk_users_role  FOREIGN KEY (role_id) REFERENCES roles (id),
    CONSTRAINT ck_users_email CHECK (email LIKE '%_@_%._%'),
    CONSTRAINT ck_users_phone CHECK (phone IS NULL OR phone NOT LIKE '%[^0-9+ ]%')
);
GO

/* ---------- districts (Elazığ'ın 11 ilçesi) ---------- */
CREATE TABLE districts (
    id   INT IDENTITY(1,1) NOT NULL,
    name NVARCHAR(50) NOT NULL,
    CONSTRAINT pk_districts      PRIMARY KEY (id),
    CONSTRAINT uq_districts_name UNIQUE (name)
);
GO

/* ---------- addresses (konum: geography, SRID 4326) ---------- */
CREATE TABLE addresses (
    id           INT IDENTITY(1,1) NOT NULL,
    user_id      INT           NOT NULL,
    district_id  INT           NOT NULL,
    title        NVARCHAR(50)  NULL,          -- örn. Ev, İş yeri
    address_line NVARCHAR(250) NOT NULL,
    location     GEOGRAPHY     NOT NULL,
    is_deleted   BIT           NOT NULL CONSTRAINT df_addresses_is_deleted DEFAULT 0,
    created_at   DATETIME2(0)  NOT NULL CONSTRAINT df_addresses_created_at DEFAULT SYSDATETIME(),
    updated_at   DATETIME2(0)  NOT NULL CONSTRAINT df_addresses_updated_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_addresses          PRIMARY KEY (id),
    CONSTRAINT fk_addresses_user     FOREIGN KEY (user_id)     REFERENCES users (id),
    CONSTRAINT fk_addresses_district FOREIGN KEY (district_id) REFERENCES districts (id),
    -- Konum bir nokta olmalı, SRID 4326 olmalı ve Elazığ'ı kapsayan kaba
    -- dikdörtgenin içinde kalmalı (kaba sınır, gerçek il sınırı değildir).
    CONSTRAINT ck_addresses_location CHECK (
        location.STSrid = 4326
        AND location.STGeometryType() = 'Point'
        AND location.Lat  BETWEEN 38.2 AND 39.2
        AND location.Long BETWEEN 38.4 AND 40.4
    )
);
GO

/* ---------- yabancı anahtar indexleri ---------- */
CREATE INDEX ix_users_role_id        ON users (role_id);
CREATE INDEX ix_addresses_user_id    ON addresses (user_id);
CREATE INDEX ix_addresses_district_id ON addresses (district_id);
GO
