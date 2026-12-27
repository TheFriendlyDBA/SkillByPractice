/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: adds two tables, dbo.DailyPrices and dbo.Products, to the SalesLab database. Works on SQL Server 2017 and later.
Safe to re-run: it drops and recreates only these two tables.

Data (the same rows on every server, nothing is random):
  10,000 products x 2,000 days (2020-07-11 to 2025-12-31) = 20,000,000 rows.
  The supplier sends a price only when it changes. Every other day the price is blank (NULL).
  Most products change price every 5 to 30 days. 1 product in 10 almost never changes.
  1 product in 5 has blank days before its first price: there is nothing to fill them with.
Small PC? Change @Products below to 1000. Your numbers will be smaller, the lesson is the same.
No SalesLab yet? CREATE DATABASE SalesLab; is enough for this video.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.DailyPrices;
GO
CREATE TABLE dbo.DailyPrices
(
    ProductID int           NOT NULL,
    PriceDate date          NOT NULL,
    Price     decimal(10,2) NULL,             -- NULL = no change, the last price is still valid
    FileName  varchar(60)   NOT NULL,         -- the supplier file, makes the row a normal width
    CONSTRAINT PK_DailyPrices PRIMARY KEY CLUSTERED (ProductID, PriceDate)
);
GO

DECLARE @Products int = 10000;                -- 1000 on a small PC

WITH n AS
(
    SELECT TOP (10000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_columns a CROSS JOIN sys.all_columns b
),
p AS          -- Gap = days between two price changes, FirstDay = the day of the first price
(
    SELECT i AS ProductID,
           CASE WHEN i % 10 = 0 THEN 600 + i % 700 ELSE 5 + (i * 7) % 26 END AS Gap,
           CASE WHEN i % 5  = 1 THEN 30 + i % 300 ELSE 0 END                 AS FirstDay
    FROM n
    WHERE i <= @Products
),
d AS
(
    SELECT i - 1 AS DayNo FROM n WHERE i <= 2000
)
INSERT dbo.DailyPrices WITH (TABLOCK) (ProductID, PriceDate, Price, FileName)
SELECT p.ProductID,
       DATEADD(DAY, d.DayNo, '2020-07-11'),
       CASE WHEN d.DayNo >= p.FirstDay AND (d.DayNo - p.FirstDay) % p.Gap = 0
            THEN CAST(10 + (p.ProductID * 37) % 400                                   -- the usual price
                      + ((CAST(d.DayNo AS bigint) * 7919 + p.ProductID * 31) % 3000) / 100.0  -- goes up and down
                 AS decimal(10,2)) END,
       CONCAT('prices_', CONVERT(char(8), DATEADD(DAY, d.DayNo, '2020-07-11'), 112), '_supplier_', p.ProductID % 50, '.csv')
FROM p CROSS JOIN d
ORDER BY p.ProductID, d.DayNo;
GO
UPDATE STATISTICS dbo.DailyPrices WITH FULLSCAN;
GO

DROP TABLE IF EXISTS dbo.Products;
CREATE TABLE dbo.Products (ProductID int NOT NULL CONSTRAINT PK_Products PRIMARY KEY);
INSERT dbo.Products SELECT DISTINCT ProductID FROM dbo.DailyPrices;
GO

-- What we built
SELECT COUNT(*)                AS AllRows,
       COUNT(Price)            AS WithPrice,
       COUNT(*) - COUNT(Price) AS Blank,
       COUNT(DISTINCT ProductID) AS Products
FROM dbo.DailyPrices;
GO
