/* =====================================================================
   Pati İzi - Spatial index benchmark
   Sorumlu : Büşra
   Not     : pati_db'ye dokunmaz, ayrı bir pati_bench veritabanı kurar.
             sqlcmd'ye -I verilmeli (spatial index için QUOTED_IDENTIFIER ON).
   ===================================================================== */
SET NOCOUNT ON;
USE master;
GO
IF DB_ID('pati_bench') IS NOT NULL
BEGIN
    ALTER DATABASE pati_bench SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE pati_bench;
END;
CREATE DATABASE pati_bench COLLATE Turkish_CI_AS;
GO
USE pati_bench;
GO
CREATE TABLE bench_addresses (
    id       INT       NOT NULL CONSTRAINT pk_bench_addresses PRIMARY KEY,
    location GEOGRAPHY NOT NULL,
    address_line NVARCHAR(250) NOT NULL
);
CREATE TABLE bench_results (
    phase     NVARCHAR(30)  NOT NULL,
    radius_km INT           NOT NULL,
    queries   INT           NOT NULL,
    avg_ms    DECIMAL(10,2) NOT NULL,
    avg_rows  DECIMAL(10,1) NOT NULL
);
GO
PRINT N'--- 1.000.000 sahte adres uretiliyor (Elazig sinirlari icinde)';
;WITH n AS (
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO bench_addresses (id, location, address_line)
SELECT i,
       geography::Point(38.30 + (ABS(CHECKSUM(i * 7919)   % 700000))  / 1000000.0,
                        38.80 + (ABS(CHECKSUM(i * 104729) % 1400000)) / 1000000.0, 4326),
       REPLICATE(N'Ornek Mahalle Ornek Sokak No:', 5) + CAST(i AS NVARCHAR(12))
FROM n;
SELECT COUNT(*) AS toplam_satir FROM bench_addresses;
GO
CREATE PROCEDURE dbo.sp_bench @phase NVARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @r INT, @k INT, @m FLOAT, @g GEOGRAPHY, @cnt INT,
            @rows BIGINT, @tot BIGINT, @t0 DATETIME2;
    DECLARE rc CURSOR LOCAL FAST_FORWARD FOR SELECT v FROM (VALUES (1),(2),(5),(10)) x(v) ORDER BY v;
    OPEN rc;
    FETCH NEXT FROM rc INTO @r;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @m = @r * 1000.0;
        SET @k = 0; SET @rows = 0; SET @tot = 0;
        WHILE @k < 20
        BEGIN
            SET @g = geography::Point(38.40 + @k * 0.025, 39.00 + @k * 0.05, 4326);
            SET @t0 = SYSDATETIME();
            SELECT @cnt = COUNT(*) FROM bench_addresses WHERE location.STDistance(@g) <= @m OPTION (MAXDOP 1);
            SET @tot  += DATEDIFF_BIG(MICROSECOND, @t0, SYSDATETIME());
            SET @rows += @cnt;
            SET @k += 1;
        END;
        INSERT INTO bench_results VALUES (@phase, @r, 20, @tot / 20000.0, @rows / 20.0);
        FETCH NEXT FROM rc INTO @r;
    END;
    CLOSE rc; DEALLOCATE rc;
END;
GO
PRINT N'=== 1. INDEKS YOK: isinma turu + olcum';
EXEC dbo.sp_bench N'isinma';
DELETE FROM bench_results;
EXEC dbo.sp_bench N'indeks_yok';
GO
PRINT N'=== 1b. INDEKS YOK: tek sorgu, IO ve sure (5 km)';
DECLARE @g GEOGRAPHY = geography::Point(38.60, 39.20, 4326);
DECLARE @m FLOAT = 5000;
SET STATISTICS IO ON; SET STATISTICS TIME ON;
SELECT COUNT(*) AS bulunan FROM bench_addresses WHERE location.STDistance(@g) <= @m;
SET STATISTICS IO OFF; SET STATISTICS TIME OFF;
GO
PRINT N'=== 2. SPATIAL INDEX olusturuluyor';
DECLARE @t DATETIME2 = SYSDATETIME();
CREATE SPATIAL INDEX ix_bench_location ON bench_addresses (location) USING GEOGRAPHY_AUTO_GRID;
SELECT DATEDIFF(MILLISECOND, @t, SYSDATETIME()) AS indeks_olusturma_ms;
GO
PRINT N'=== 3. INDEKS VAR: isinma turu + olcum';
EXEC dbo.sp_bench N'isinma';
DELETE FROM bench_results WHERE phase = N'isinma';
EXEC dbo.sp_bench N'indeks_var';
GO
PRINT N'=== 3b. INDEKS VAR: tek sorgu, IO ve sure (5 km)';
DECLARE @g GEOGRAPHY = geography::Point(38.60, 39.20, 4326);
DECLARE @m FLOAT = 5000;
SET STATISTICS IO ON; SET STATISTICS TIME ON;
SELECT COUNT(*) AS bulunan FROM bench_addresses WHERE location.STDistance(@g) <= @m;
SET STATISTICS IO OFF; SET STATISTICS TIME OFF;
GO
PRINT N'=== 4. KARSILASTIRMA (20 merkez noktasinin ortalamasi)';
SELECT a.radius_km,
       a.avg_rows                                              AS ort_bulunan_satir,
       a.avg_ms                                                AS indeksiz_ms,
       b.avg_ms                                                AS indeksli_ms,
       CAST(a.avg_ms / NULLIF(b.avg_ms, 0) AS DECIMAL(8,1))    AS kat_hizlanma,
       CASE WHEN a.avg_rows = b.avg_rows THEN N'evet' ELSE N'HAYIR' END AS sonuc_ayni_mi
FROM bench_results a
JOIN bench_results b ON b.radius_km = a.radius_km AND b.phase = N'indeks_var'
WHERE a.phase = N'indeks_yok'
ORDER BY a.radius_km;
GO
