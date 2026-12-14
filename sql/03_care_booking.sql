/* =====================================================================
   03_care_booking.sql
   Modül    : Bakım Hizmeti ve Rezervasyon
   Sorumlu  : İkra
   Tablolar : providers, services, availability, bookings
   Sıra     : 3 (01_core.sql ve 02_pets.sql çalıştırılmış olmalı)
   Not      : providers.avg_rating ve review_count alanları Nurşin'in
              trg_update_avg_rating trigger'ı tarafından güncellenir.
   ===================================================================== */
USE pati_db;
GO

/* ---------- providers (Bakıcı ve klinik profilleri) ---------- */
CREATE TABLE providers (
    id            INT IDENTITY(1,1) NOT NULL,
    user_id       INT           NOT NULL,
    address_id    INT           NOT NULL,
    business_name NVARCHAR(150) NOT NULL,
    provider_type NVARCHAR(20)  NOT NULL,
    bio           NVARCHAR(500) NULL,
    avg_rating    DECIMAL(3,2)  NOT NULL CONSTRAINT df_providers_avg_rating DEFAULT 0.00,
    review_count  INT           NOT NULL CONSTRAINT df_providers_review_count DEFAULT 0,
    is_deleted    BIT           NOT NULL CONSTRAINT df_providers_is_deleted DEFAULT 0,
    created_at    DATETIME2(0)  NOT NULL CONSTRAINT df_providers_created_at DEFAULT SYSDATETIME(),
    updated_at    DATETIME2(0)  NOT NULL CONSTRAINT df_providers_updated_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_providers         PRIMARY KEY (id),
    CONSTRAINT uq_providers_user    UNIQUE (user_id),
    CONSTRAINT fk_providers_user    FOREIGN KEY (user_id)    REFERENCES users (id),
    CONSTRAINT fk_providers_address FOREIGN KEY (address_id) REFERENCES addresses (id),
    CONSTRAINT ck_providers_type    CHECK (provider_type IN (N'sitter', N'vet', N'clinic')),
    CONSTRAINT ck_providers_rating  CHECK (avg_rating BETWEEN 0.00 AND 5.00),
    CONSTRAINT ck_providers_reviews CHECK (review_count >= 0)
);
GO

/* ---------- services (Sunulan hizmetler ve fiyatları) ---------- */
CREATE TABLE services (
    id               INT IDENTITY(1,1) NOT NULL,
    provider_id      INT           NOT NULL,
    title            NVARCHAR(100) NOT NULL,
    description      NVARCHAR(500) NULL,
    price            DECIMAL(10,2) NOT NULL,
    duration_minutes INT           NOT NULL,
    is_active        BIT           NOT NULL CONSTRAINT df_services_is_active DEFAULT 1,
    created_at       DATETIME2(0)  NOT NULL CONSTRAINT df_services_created_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_services          PRIMARY KEY (id),
    CONSTRAINT fk_services_provider FOREIGN KEY (provider_id) REFERENCES providers (id),
    CONSTRAINT ck_services_price    CHECK (price > 0),
    CONSTRAINT ck_services_duration CHECK (duration_minutes > 0)
);
GO

/* ---------- availability (Müsaitlik aralıkları: 1=Pazartesi .. 7=Pazar) ---------- */
CREATE TABLE availability (
    id           INT IDENTITY(1,1) NOT NULL,
    provider_id  INT     NOT NULL,
    day_of_week  TINYINT NOT NULL,
    start_time   TIME(0) NOT NULL,
    end_time     TIME(0) NOT NULL,
    is_available BIT     NOT NULL CONSTRAINT df_availability_is_available DEFAULT 1,
    CONSTRAINT pk_availability          PRIMARY KEY (id),
    CONSTRAINT fk_availability_provider FOREIGN KEY (provider_id) REFERENCES providers (id),
    CONSTRAINT ck_availability_day      CHECK (day_of_week BETWEEN 1 AND 7),
    CONSTRAINT ck_availability_time     CHECK (end_time > start_time)
);
GO

/* ---------- bookings (Rezervasyonlar) ---------- */
CREATE TABLE bookings (
    id             INT IDENTITY(1,1) NOT NULL,
    user_id        INT           NOT NULL,
    pet_id         INT           NOT NULL,
    service_id     INT           NOT NULL,
    start_time     DATETIME2(0)  NOT NULL,
    end_time       DATETIME2(0)  NOT NULL,
    total_price    DECIMAL(10,2) NOT NULL,
    status         NVARCHAR(20)  NOT NULL CONSTRAINT df_bookings_status DEFAULT N'pending',
    payment_status NVARCHAR(20)  NOT NULL CONSTRAINT df_bookings_payment_status DEFAULT N'unpaid',
    created_at     DATETIME2(0)  NOT NULL CONSTRAINT df_bookings_created_at DEFAULT SYSDATETIME(),
    updated_at     DATETIME2(0)  NOT NULL CONSTRAINT df_bookings_updated_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_bookings         PRIMARY KEY (id),
    CONSTRAINT fk_bookings_user    FOREIGN KEY (user_id)    REFERENCES users (id),
    CONSTRAINT fk_bookings_pet     FOREIGN KEY (pet_id)     REFERENCES pets (id),
    CONSTRAINT fk_bookings_service FOREIGN KEY (service_id) REFERENCES services (id),
    CONSTRAINT ck_bookings_time    CHECK (end_time > start_time),
    CONSTRAINT ck_bookings_price   CHECK (total_price >= 0),
    CONSTRAINT ck_bookings_status  CHECK (status IN (N'pending', N'confirmed', N'completed', N'cancelled')),
    CONSTRAINT ck_bookings_payment CHECK (payment_status IN (N'unpaid', N'paid', N'refunded'))
);
GO

/* ---------- yabancı anahtar indexleri ---------- */
CREATE INDEX ix_providers_address_id    ON providers (address_id);
CREATE INDEX ix_services_provider_id    ON services (provider_id);
CREATE INDEX ix_availability_provider_id ON availability (provider_id);
CREATE INDEX ix_bookings_user_id        ON bookings (user_id);
CREATE INDEX ix_bookings_pet_id         ON bookings (pet_id);
CREATE INDEX ix_bookings_service_id     ON bookings (service_id);
GO