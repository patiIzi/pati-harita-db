/* =====================================================================
   05_shop.sql
   Modül    : Pazaryeri (basit mağaza)
   Sorumlu  : Büşra
   Tablolar : product_categories, products, orders, order_items
   Sıra     : 5 (01_core.sql çalıştırılmış olmalı: users, addresses)
   Not      : Sepet yok. Ödeme, siparişin payment_status alanıdır.
              Sipariş toplamı saklanmaz, fn_order_total ile kalemlerden
              hesaplanır (3NF).
   ===================================================================== */
USE pati_db;
GO

/* ---------- product_categories ---------- */
CREATE TABLE product_categories (
    id   INT IDENTITY(1,1) NOT NULL,
    name NVARCHAR(60) NOT NULL,
    CONSTRAINT pk_product_categories      PRIMARY KEY (id),
    CONSTRAINT uq_product_categories_name UNIQUE (name)
);
GO

/* ---------- products ---------- */
CREATE TABLE products (
    id          INT IDENTITY(1,1) NOT NULL,
    category_id INT            NOT NULL,
    name        NVARCHAR(100)  NOT NULL,
    description NVARCHAR(300)  NULL,
    price       DECIMAL(10,2)  NOT NULL,
    stock       INT            NOT NULL CONSTRAINT df_products_stock DEFAULT 0,
    is_deleted  BIT            NOT NULL CONSTRAINT df_products_is_deleted DEFAULT 0,
    created_at  DATETIME2(0)   NOT NULL CONSTRAINT df_products_created_at DEFAULT SYSDATETIME(),
    updated_at  DATETIME2(0)   NOT NULL CONSTRAINT df_products_updated_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_products          PRIMARY KEY (id),
    CONSTRAINT uq_products_name     UNIQUE (name),
    CONSTRAINT fk_products_category FOREIGN KEY (category_id) REFERENCES product_categories (id),
    CONSTRAINT ck_products_price    CHECK (price > 0),
    CONSTRAINT ck_products_stock    CHECK (stock >= 0)
);
GO

/* ---------- orders ---------- */
CREATE TABLE orders (
    id             INT IDENTITY(1,1) NOT NULL,
    user_id        INT           NOT NULL,
    address_id     INT           NOT NULL,      -- teslimat adresi
    status         NVARCHAR(20)  NOT NULL CONSTRAINT df_orders_status DEFAULT N'pending',
    payment_status NVARCHAR(20)  NOT NULL CONSTRAINT df_orders_payment_status DEFAULT N'unpaid',
    order_date     DATETIME2(0)  NOT NULL CONSTRAINT df_orders_order_date DEFAULT SYSDATETIME(),
    created_at     DATETIME2(0)  NOT NULL CONSTRAINT df_orders_created_at DEFAULT SYSDATETIME(),
    updated_at     DATETIME2(0)  NOT NULL CONSTRAINT df_orders_updated_at DEFAULT SYSDATETIME(),
    CONSTRAINT pk_orders         PRIMARY KEY (id),
    CONSTRAINT fk_orders_user    FOREIGN KEY (user_id)    REFERENCES users (id),
    CONSTRAINT fk_orders_address FOREIGN KEY (address_id) REFERENCES addresses (id),
    CONSTRAINT ck_orders_status  CHECK (status IN (N'pending', N'confirmed', N'shipped', N'delivered', N'cancelled')),
    CONSTRAINT ck_orders_payment CHECK (payment_status IN (N'unpaid', N'paid', N'refunded'))
);
GO

/* ---------- order_items ---------- */
CREATE TABLE order_items (
    id         INT IDENTITY(1,1) NOT NULL,
    order_id   INT           NOT NULL,
    product_id INT           NOT NULL,
    quantity   INT           NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,          -- sipariş anındaki fiyat
    CONSTRAINT pk_order_items         PRIMARY KEY (id),
    CONSTRAINT uq_order_items_product UNIQUE (order_id, product_id),
    CONSTRAINT fk_order_items_order   FOREIGN KEY (order_id)   REFERENCES orders (id) ON DELETE CASCADE,
    CONSTRAINT fk_order_items_product FOREIGN KEY (product_id) REFERENCES products (id),
    CONSTRAINT ck_order_items_qty     CHECK (quantity > 0),
    CONSTRAINT ck_order_items_price   CHECK (unit_price > 0)
);
GO

/* ---------- yabancı anahtar indexleri ---------- */
CREATE INDEX ix_products_category_id  ON products (category_id);
CREATE INDEX ix_orders_user_id        ON orders (user_id);
CREATE INDEX ix_orders_address_id     ON orders (address_id);
CREATE INDEX ix_order_items_product_id ON order_items (product_id);
GO
