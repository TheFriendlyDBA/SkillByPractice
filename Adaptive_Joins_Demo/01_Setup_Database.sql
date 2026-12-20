/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the AdaptiveJoinDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database. Works on SQL Server 2017 and later.

Data:
  dbo.Products  200,000 products, 20 categories. Wide rows (a long description),
                so reading the whole table costs real work.
  dbo.Orders    1,200,000 orders.
                Store 1 is the big online store: 200,000 orders.
                Stores 2 to 1001 are small shops: 1,000 orders each.
Indexes: Products has its primary key on ProductID (so a nested loops join can seek it).
         Orders has an index on StoreID that covers the query.
dbo.StoreSales @StoreID: sales per category for one store. The same procedure is called
         for small shops (a few rows) and for the big store (a million rows).

The database starts at compatibility level 140 (SQL Server 2017 behaviour).
Feedback features of newer versions are turned off, so every run shows the optimizer's own choice.
MAXDOP is 1 so plans are simple to read.
Takes about 30-60 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('AdaptiveJoinDemo') IS NOT NULL
BEGIN
    ALTER DATABASE AdaptiveJoinDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE AdaptiveJoinDemo;
END
GO

CREATE DATABASE AdaptiveJoinDemo;
GO
ALTER DATABASE AdaptiveJoinDemo SET RECOVERY SIMPLE;
ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 140;   -- SQL Server 2017 behaviour
GO

USE AdaptiveJoinDemo;
GO

-- One thread keeps the plans simple to read
ALTER DATABASE SCOPED CONFIGURATION SET MAXDOP = 1;
GO

-- Newer versions can learn from one run and change the next one.
-- Turned off so the demo shows the optimizer's own choice every time.
-- Each setting only exists on some versions, so unknown ones are skipped.
DECLARE @setting sysname, @sql nvarchar(400);
DECLARE settings CURSOR LOCAL FAST_FORWARD FOR
    SELECT s FROM (VALUES ('ROW_MODE_MEMORY_GRANT_FEEDBACK'),        -- 2019+
                          ('BATCH_MODE_MEMORY_GRANT_FEEDBACK'),      -- 2019+
                          ('DISABLE_BATCH_MODE_MEMORY_GRANT_FEEDBACK'), -- 2017 name (ON = disabled)
                          ('PARAMETER_SENSITIVE_PLAN_OPTIMIZATION'), -- 2022+
                          ('CE_FEEDBACK'),                           -- 2022+
                          ('DOP_FEEDBACK'),                          -- 2022+
                          ('OPTIONAL_PARAMETER_OPTIMIZATION')        -- 2025+
                   ) AS v(s);
OPEN settings;
FETCH NEXT FROM settings INTO @setting;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF EXISTS (SELECT 1 FROM sys.database_scoped_configurations WHERE name = @setting)
       OR (@setting LIKE 'DISABLE%' AND SERVERPROPERTY('ProductMajorVersion') = '14')  -- 2017 accepts it but doesn't list it
    BEGIN
        SET @sql = N'ALTER DATABASE SCOPED CONFIGURATION SET ' + @setting
                 + CASE WHEN @setting LIKE 'DISABLE%' THEN N' = ON;' ELSE N' = OFF;' END;
        EXEC (@sql);
    END
    FETCH NEXT FROM settings INTO @setting;
END
CLOSE settings; DEALLOCATE settings;
GO

CREATE TABLE dbo.Products
(
    ProductID   int           NOT NULL CONSTRAINT PK_Products PRIMARY KEY CLUSTERED,
    ProductName varchar(50)   NOT NULL,
    Category    varchar(20)   NOT NULL,
    Price       decimal(10,2) NOT NULL,
    Description char(400)     NOT NULL DEFAULT ''   -- makes each row wide, like a real table
);

CREATE TABLE dbo.Orders
(
    OrderID    int           NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    StoreID    int           NOT NULL,
    ProductID  int           NOT NULL,
    OrderDate  date          NOT NULL,
    Quantity   int           NOT NULL,
    Amount     decimal(10,2) NOT NULL
);
GO

-- 200,000 products in 20 categories
WITH n AS
(
    SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT dbo.Products WITH (TABLOCK) (ProductID, ProductName, Category, Price, Description)
SELECT i,
       CONCAT('Product ', i),
       CONCAT('Category ', RIGHT(CONCAT('0', i % 20 + 1), 2)),
       CAST(5 + i % 200 AS decimal(10,2)),
       'Product description'
FROM n;
GO

-- 1,200,000 orders. Every 6th row: store 1 (the big online store), 200,000 orders.
-- The other rows: stores 2 to 1001 take turns, 1,000 orders each.
WITH n AS
(
    SELECT TOP (1200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT dbo.Orders WITH (TABLOCK) (OrderID, StoreID, ProductID, OrderDate, Quantity, Amount)
SELECT i,
       CASE WHEN i % 6 = 0 THEN 1 ELSE 2 + (i - i / 6 - 1) % 1000 END,
       (i * 7919) % 200003 % 200000 + 1,          -- spreads each store over many products
       DATEADD(DAY, i % 1461, '2023-01-01'),
       1 + i % 5,
       CAST(10 + i % 490 AS decimal(10,2))
FROM n;
GO

CREATE INDEX IX_Orders_StoreID ON dbo.Orders (StoreID) INCLUDE (ProductID, Amount);
UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
UPDATE STATISTICS dbo.Products WITH FULLSCAN;
GO

-- The query: sales per category for one store
CREATE PROCEDURE dbo.StoreSales @StoreID int
AS
SET NOCOUNT ON;
SELECT p.Category,
       COUNT(*)      AS Orders,
       SUM(o.Amount) AS Sales
FROM dbo.Orders AS o
JOIN dbo.Products AS p ON p.ProductID = o.ProductID
WHERE o.StoreID = @StoreID
GROUP BY p.Category
ORDER BY p.Category;
GO

SELECT (SELECT COUNT(*) FROM dbo.Products)                  AS Products,
       COUNT(*)                                             AS Orders,
       SUM(CASE WHEN StoreID = 1 THEN 1 ELSE 0 END)         AS Store1_Orders,
       SUM(CASE WHEN StoreID = 2 THEN 1 ELSE 0 END)         AS Store2_Orders,
       COUNT(DISTINCT StoreID)                              AS Stores
FROM dbo.Orders;
GO

-- Start the demo with an empty plan cache for this database only
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
