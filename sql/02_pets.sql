/* =====================================================================
   02_pets.sql
   Modül    : Evcil Hayvan
   Sorumlu  : İkra
   Tablolar : species, breeds, pets, vaccinations, health_records
   Sıra     : 2 (01_core.sql çalıştırılmış olmalı: users)
   Not      : Boş veritabanında 01_core.sql sonrasında çalıştırılır.
   ===================================================================== */
USE pati_db;
GO

/* ---------- species (Hayvan türleri: Kedi, Köpek, Kuş vb.) ---------- */
CREATE TABLE species (
    id   INT IDENTITY(1,1) NOT NULL,
    name NVARCHAR(50) NOT NULL,
    CONSTRAINT pk_species      PRIMARY KEY (id),
    CONSTRAINT uq_species_name UNIQUE (name)
);
GO

/* ---------- breeds (Irklar) ---------- */
CREATE TABLE breeds (
    id         INT IDENTITY(1,1) NOT NULL,
    species_id INT           NOT NULL,
    name       NVARCHAR(100) NOT NULL,
    CONSTRAINT pk_breeds         PRIMARY KEY (id),
    CONSTRAINT uq_breeds_species UNIQUE (species_id, name),
    CONSTRAINT fk_breeds_species FOREIGN KEY (species_id) REFERENCES species (id)
);
GO

/* ---------- pets (Evcil hayvan profilleri) ---------- */
CREATE TABLE pets (
    id          INT IDENTITY(1,1) NOT NULL,
    owner_id    INT           NOT NULL,
    breed_id    INT           NOT NULL,
    name        NVARCHAR(100) NOT NULL,
    birth_date  DATE          NULL,
    gender      NVARCHAR(10)  NOT NULL CONSTRAINT df_pets_gender DEFAULT N'unknown',
    weight_kg   DECIMAL(5,2)  NULL,
    is_neutered BIT           NOT NULL CONSTRAINT df_pets_is_neutered DEFAULT 0,
    notes       NVARCHAR(500) NULL,
    is_deleted  BIT           NOT NULL CONSTRAINT df_pets_is_deleted DEFAULT 0,
    created_at  DATETIME2(0)  NOT NULL CONSTRAINT df_pets_created_at DEFAULT SYSDATETIME(),
    updated_at  DATETIME2(0)  NOT NULL CONSTRAINT df_pets_updated_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_pets        PRIMARY KEY (id),
    CONSTRAINT fk_pets_owner  FOREIGN KEY (owner_id) REFERENCES users (id),
    CONSTRAINT fk_pets_breed  FOREIGN KEY (breed_id) REFERENCES breeds (id),
    CONSTRAINT ck_pets_gender CHECK (gender IN (N'male', N'female', N'unknown')),
    CONSTRAINT ck_pets_weight CHECK (weight_kg IS NULL OR weight_kg > 0)
);
GO

/* ---------- vaccinations (Aşı kayıtları) ---------- */
CREATE TABLE vaccinations (
    id                INT IDENTITY(1,1) NOT NULL,
    pet_id            INT           NOT NULL,
    vaccine_name      NVARCHAR(100) NOT NULL,
    administered_date DATETIME2(0)  NOT NULL,
    next_due_date     DATETIME2(0)  NULL,
    vet_name          NVARCHAR(100) NULL,
    created_at        DATETIME2(0)  NOT NULL CONSTRAINT df_vaccinations_created_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_vaccinations       PRIMARY KEY (id),
    CONSTRAINT fk_vaccinations_pet   FOREIGN KEY (pet_id) REFERENCES pets (id),
    CONSTRAINT ck_vaccinations_dates CHECK (next_due_date IS NULL OR next_due_date >= administered_date)
);
GO

/* ---------- health_records (Sağlık kayıtları) ---------- */
CREATE TABLE health_records (
    id         INT IDENTITY(1,1) NOT NULL,
    pet_id     INT           NOT NULL,
    visit_date DATETIME2(0)  NOT NULL,
    diagnosis  NVARCHAR(250) NOT NULL,
    treatment  NVARCHAR(500) NULL,
    notes      NVARCHAR(500) NULL,
    created_at DATETIME2(0)  NOT NULL CONSTRAINT df_health_records_created_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_health_records     PRIMARY KEY (id),
    CONSTRAINT fk_health_records_pet FOREIGN KEY (pet_id) REFERENCES pets (id)
);
GO

/* ---------- yabancı anahtar indexleri ---------- */
CREATE INDEX ix_breeds_species_id       ON breeds (species_id);
CREATE INDEX ix_pets_owner_id           ON pets (owner_id);
CREATE INDEX ix_pets_breed_id           ON pets (breed_id);
CREATE INDEX ix_vaccinations_pet_id     ON vaccinations (pet_id);
CREATE INDEX ix_health_records_pet_id   ON health_records (pet_id);
GO