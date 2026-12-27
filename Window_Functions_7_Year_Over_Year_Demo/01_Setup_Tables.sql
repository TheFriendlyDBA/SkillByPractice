/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: adds four tables to the SalesLab database (made by Video 1 of this series).
Safe to re-run: it drops and recreates only these four tables. Works on SQL Server 2017 and later.
  dbo.Months         60 months, 2021 to 2025. This is our calendar table.
  dbo.SalesProducts  100,000 products.
  dbo.ProductSales   one row per product and month. A month without sales has NO row:
                     7 products in 10 sell every month. The other 3 are slow sellers and miss about
                     1 month in 15. That is about 1 month in 50 of the whole table.
                     Nothing is random, every server gets the same rows.
  dbo.OrdersSample   1 order in 20 from dbo.Orders, 1 million rows, for the related issues in file 09.
The clustered key starts with the month, because sales are loaded month by month.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.ProductSales;
DROP TABLE IF EXISTS dbo.SalesProducts;
DROP TABLE IF EXISTS dbo.Months;
DROP TABLE IF EXISTS dbo.OrdersSample;
GO

CREATE TABLE dbo.Months
(
    MonthStart date NOT NULL CONSTRAINT PK_Months PRIMARY KEY CLUSTERED,
    SalesYear  int  NOT NULL
);
CREATE TABLE dbo.SalesProducts
(
    ProductID   int         NOT NULL CONSTRAINT PK_SalesProducts PRIMARY KEY CLUSTERED,
    ProductName varchar(50) NOT NULL
);
CREATE TABLE dbo.ProductSales
(
    MonthStart date          NOT NULL,
    ProductID  int           NOT NULL,
    Units      int           NOT NULL,
    Amount     decimal(12,2) NOT NULL,
    CONSTRAINT PK_ProductSales PRIMARY KEY CLUSTERED (MonthStart, ProductID)
);
GO

INSERT dbo.Months (MonthStart, SalesYear)
SELECT DATEADD(MONTH, n, '2021-01-01'), 2021 + n / 12
FROM (SELECT TOP (60) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS int) - 1 AS n
      FROM sys.all_columns) AS x;

INSERT dbo.SalesProducts WITH (TABLOCK) (ProductID, ProductName)
SELECT i, CONCAT('Product ', i)
FROM (SELECT TOP (100000) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS int) AS i
      FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b) AS x;
GO

WITH numbered AS      -- one row for every product and month, with a fixed number for each
(
    SELECT m.MonthStart, p.ProductID,
           (CAST(p.ProductID AS bigint) * 60 + DATEDIFF(MONTH, '2021-01-01', m.MonthStart) + 1)
             * 1220703125 % 2147483647 AS n
    FROM dbo.SalesProducts AS p CROSS JOIN dbo.Months AS m
),
grid AS               -- mixed once more, so it looks random
(
    SELECT MonthStart, ProductID, n * (n % 1009 + 1) % 2147483647 AS h
    FROM numbered
),
sales AS              -- slow sellers have months without sales, 1 row in 1000 ends at zero (all returned)
(
    SELECT MonthStart, ProductID,
           CASE WHEN h % 1000 = 7 THEN 0
                ELSE 10 + ProductID % 90 + CAST(h / 50 % 40 AS int)
                     + CASE WHEN MONTH(MonthStart) IN (11, 12) THEN 30 ELSE 0 END END AS Units
    FROM grid
    WHERE ProductID % 10 < 7 OR h % 15 <> 0
)
INSERT dbo.ProductSales WITH (TABLOCK) (MonthStart, ProductID, Units, Amount)
SELECT MonthStart, ProductID, Units, Units * (5 + ProductID % 200)
FROM sales
ORDER BY MonthStart, ProductID;
GO
UPDATE STATISTICS dbo.ProductSales  WITH FULLSCAN;
UPDATE STATISTICS dbo.SalesProducts WITH FULLSCAN;
UPDATE STATISTICS dbo.Months        WITH FULLSCAN;
GO

-- One million orders with a date AND a time
SELECT OrderID, OrderDate, Amount
INTO dbo.OrdersSample
FROM dbo.Orders
WHERE OrderID % 20 = 1;
ALTER TABLE dbo.OrdersSample ADD CONSTRAINT PK_OrdersSample PRIMARY KEY CLUSTERED (OrderID);
CREATE INDEX IX_OrdersSample_OrderDate ON dbo.OrdersSample (OrderDate) INCLUDE (Amount);
GO

-- What we built
SELECT COUNT(*) AS SalesRows, 100000 * 60 - COUNT(*) AS MissingMonths FROM dbo.ProductSales;
GO
