-- sql/04_community.sql
-- Pati İzi - Topluluk, Etkileşim ve Değerlendirme Modülü (SQL Server / T-SQL)

SET NOCOUNT ON;
GO

-- 1. posts
CREATE TABLE dbo.posts (
    id              INT IDENTITY(1,1) NOT NULL,
    user_id         INT NOT NULL,
    title           NVARCHAR(150) NULL,
    body            NVARCHAR(MAX) NOT NULL,
    post_type       NVARCHAR(20) NOT NULL DEFAULT N'general',
    is_deleted      BIT NOT NULL DEFAULT 0,
    created_at      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    updated_at      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_posts PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_posts_users FOREIGN KEY (user_id)
        REFERENCES dbo.users (id) ON DELETE NO ACTION,
    CONSTRAINT CK_posts_type CHECK (post_type IN (N'general', N'lost_pet', N'found_pet', N'adoption', N'tip'))
);
GO

-- 2. comments
CREATE TABLE dbo.comments (
    id                  INT IDENTITY(1,1) NOT NULL,
    post_id             INT NOT NULL,
    user_id             INT NOT NULL,
    parent_comment_id   INT NULL,
    body                NVARCHAR(1000) NOT NULL,
    is_deleted          BIT NOT NULL DEFAULT 0,
    created_at          DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    updated_at          DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_comments PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_comments_posts FOREIGN KEY (post_id)
        REFERENCES dbo.posts (id) ON DELETE NO ACTION,
    CONSTRAINT FK_comments_users FOREIGN KEY (user_id)
        REFERENCES dbo.users (id) ON DELETE NO ACTION,
    CONSTRAINT FK_comments_parent FOREIGN KEY (parent_comment_id)
        REFERENCES dbo.comments (id) ON DELETE NO ACTION
);
GO

-- 3. likes (post veya comment beğenisi; tek hedef zorunlu)
CREATE TABLE dbo.likes (
    id              INT IDENTITY(1,1) NOT NULL,
    user_id         INT NOT NULL,
    post_id         INT NULL,
    comment_id      INT NULL,
    created_at      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_likes PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_likes_users FOREIGN KEY (user_id)
        REFERENCES dbo.users (id) ON DELETE NO ACTION,
    CONSTRAINT FK_likes_posts FOREIGN KEY (post_id)
        REFERENCES dbo.posts (id) ON DELETE CASCADE,
    CONSTRAINT FK_likes_comments FOREIGN KEY (comment_id)
        REFERENCES dbo.comments (id) ON DELETE NO ACTION,
    CONSTRAINT CK_likes_target CHECK (
        (post_id IS NOT NULL AND comment_id IS NULL)
        OR (post_id IS NULL AND comment_id IS NOT NULL)
    )
);
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_likes_user_post
    ON dbo.likes (user_id, post_id)
    WHERE post_id IS NOT NULL;
GO

CREATE UNIQUE NONCLUSTERED INDEX UX_likes_user_comment
    ON dbo.likes (user_id, comment_id)
    WHERE comment_id IS NOT NULL;
GO

-- 4. events
CREATE TABLE dbo.events (
    id              INT IDENTITY(1,1) NOT NULL,
    organizer_id    INT NOT NULL,
    title           NVARCHAR(150) NOT NULL,
    description     NVARCHAR(1000) NULL,
    location_text   NVARCHAR(200) NOT NULL,
    event_start     DATETIME2(0) NOT NULL,
    event_end       DATETIME2(0) NULL,
    status          NVARCHAR(20) NOT NULL DEFAULT N'upcoming',
    is_deleted      BIT NOT NULL DEFAULT 0,
    created_at      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    updated_at      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_events PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_events_users FOREIGN KEY (organizer_id)
        REFERENCES dbo.users (id) ON DELETE NO ACTION,
    CONSTRAINT CK_events_status CHECK (status IN (N'upcoming', N'ongoing', N'completed', N'cancelled')),
    CONSTRAINT CK_events_dates CHECK (event_end IS NULL OR event_end >= event_start)
);
GO

-- 5. event_participants
CREATE TABLE dbo.event_participants (
    id              INT IDENTITY(1,1) NOT NULL,
    event_id        INT NOT NULL,
    user_id         INT NOT NULL,
    status          NVARCHAR(20) NOT NULL DEFAULT N'going',
    joined_at       DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_event_participants PRIMARY KEY CLUSTERED (id),
    CONSTRAINT FK_event_participants_events FOREIGN KEY (event_id)
        REFERENCES dbo.events (id) ON DELETE CASCADE,
    CONSTRAINT FK_event_participants_users FOREIGN KEY (user_id)
        REFERENCES dbo.users (id) ON DELETE NO ACTION,
    CONSTRAINT CK_event_participants_status CHECK (status IN (N'going', N'interested', N'cancelled')),
    CONSTRAINT UQ_event_participants_event_user UNIQUE (event_id, user_id)
);
GO

-- 6. reviews (yalnızca completed booking için; booking_id UNIQUE)
CREATE TABLE dbo.reviews (
    id              INT IDENTITY(1,1) NOT NULL,
    booking_id      INT NOT NULL,
    provider_id     INT NOT NULL,
    reviewer_id     INT NOT NULL,
    rating          TINYINT NOT NULL,
    comment         NVARCHAR(1000) NULL,
    is_deleted      BIT NOT NULL DEFAULT 0,
    created_at      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    updated_at      DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT PK_reviews PRIMARY KEY CLUSTERED (id),
    CONSTRAINT UQ_reviews_booking UNIQUE (booking_id),
    CONSTRAINT FK_reviews_bookings FOREIGN KEY (booking_id)
        REFERENCES dbo.bookings (id) ON DELETE NO ACTION,
    CONSTRAINT FK_reviews_providers FOREIGN KEY (provider_id)
        REFERENCES dbo.providers (id) ON DELETE NO ACTION,
    CONSTRAINT FK_reviews_users FOREIGN KEY (reviewer_id)
        REFERENCES dbo.users (id) ON DELETE NO ACTION,
    CONSTRAINT CK_reviews_rating CHECK (rating BETWEEN 1 AND 5)
);
GO