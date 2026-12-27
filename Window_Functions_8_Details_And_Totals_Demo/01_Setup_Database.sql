/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates the SalesLab database, the same one as in Video 1 of this series.
Already have it? Then the build is skipped, and only the starting indexes are set. Works on SQL Server 2017 and later.

Data (the same rows on every server and every version, nothing is random):
  dbo.Customers  1,000,000 customers. 50,000 of them registered but never ordered.
  dbo.Orders     20,000,000 orders over 5 years (2021 to 2025), oldest first.
                 Uneven, like a real company: most customers have 10 to 30 orders,
                 the biggest have thousands. 200 stores, about 100,000 orders each.
                 1 order in 10 is a "split order": one checkout saved as two orders,
                 same customer, same second, different OrderID.
Indexes: only what many systems start with, one on CustomerID and one on StoreID.
Small PC? Change @Orders below to 2000000. Your numbers will be smaller, the lesson is the same.
Needs about 5 GB of disk while it builds.
*****************************************************************************************/

USE master;
GO

-- Skip the build when the Orders table is already there
IF OBJECT_ID('SalesLab.dbo.Orders') IS NOT NULL SET NOEXEC ON;
GO

CREATE DATABASE SalesLab;
GO
ALTER DATABASE SalesLab SET RECOVERY SIMPLE;
ALTER DATABASE SalesLab MODIFY FILE (NAME = SalesLab,     SIZE = 4096MB, FILEGROWTH = 512MB);
ALTER DATABASE SalesLab MODIFY FILE (NAME = SalesLab_log, SIZE = 1024MB, FILEGROWTH = 512MB);
GO

USE SalesLab;
GO

-- Newer versions can learn from one run and change the next one.
-- Turned off so every run behaves like the first run. Batch mode stays ON (the default).
DECLARE @v int = CAST(SERVERPROPERTY('ProductMajorVersion') AS int);
IF @v >= 15
BEGIN
    EXEC ('ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;');
    EXEC ('ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_MEMORY_GRANT_FEEDBACK = OFF;');
END
IF @v >= 16
    EXEC ('ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK = OFF;');
GO

CREATE TABLE dbo.Customers
(
    CustomerID   int         NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    CustomerName varchar(50) NOT NULL,
    Country      char(2)     NOT NULL
);

CREATE TABLE dbo.Orders
(
    OrderID     int           NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID  int           NOT NULL,
    StoreID     int           NOT NULL,
    OrderDate   datetime2(0)  NOT NULL,
    Amount      decimal(10,2) NOT NULL,
    ShipAddress varchar(100)  NOT NULL      -- makes each row wide, like a real table
);
GO

WITH n AS
(
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_columns a CROSS JOIN sys.all_columns b
)
INSERT dbo.Customers WITH (TABLOCK) (CustomerID, CustomerName, Country)
SELECT i, CONCAT('Customer ', i), CHOOSE(i % 5 + 1, 'US', 'CA', 'GB', 'DE', 'IN')
FROM n;
GO

DECLARE @Orders int = 20000000;            -- 2000000 on a small PC

WITH n AS
(
    SELECT TOP (@Orders) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_columns a CROSS JOIN sys.all_columns b CROSS JOIN sys.all_columns c
),
split AS       -- every 10th order repeats the customer and the time of the order before it
(
    SELECT i, CASE WHEN i % 10 = 0 THEN i - 1 ELSE i END AS checkout
    FROM n
),
spread AS      -- a fixed formula that looks random: a number from 0 to 1 for each checkout
(
    SELECT i, checkout, ((checkout * 1220703125) % 2147483647) / 2147483647.0E0 AS u
    FROM split
)
INSERT dbo.Orders WITH (TABLOCK) (OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress)
SELECT i,
       CAST(FLOOR(u * u * 950000) AS int) + 1,              -- u * u: low customer numbers buy more
       CAST((i * 630360016) % 2147483647 % 200 AS int) + 1,
       DATEADD(SECOND, CAST(checkout * (157766400.0E0 / @Orders) AS int), '2021-01-01'),
       CAST(5 + (i * 7919) % 49500 / 100.0 AS decimal(10,2)),
       CONCAT(i % 9000 + 1, ' Market Street, Building ', i % 40 + 1, ', Floor ', i % 12 + 1, ', Springfield')
FROM spread
OPTION (RECOMPILE);
GO

CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
CREATE INDEX IX_Orders_StoreID    ON dbo.Orders (StoreID);
UPDATE STATISTICS dbo.Orders    WITH FULLSCAN;
UPDATE STATISTICS dbo.Customers WITH FULLSCAN;
GO

SET NOEXEC OFF;
GO
USE SalesLab;
GO

-- Starting point for this video: no index that has both CustomerID and Amount
DROP INDEX IF EXISTS IX_Orders_Customer_Latest ON dbo.Orders;    -- from Video 1
DROP INDEX IF EXISTS IX_Orders_Customer_Amount ON dbo.Orders;    -- from this video
GO

-- What we built
SELECT COUNT(*)                   AS Orders,
       COUNT(DISTINCT CustomerID) AS CustomersWithOrders,
       MIN(OrderDate)             AS FirstOrder,
       MAX(OrderDate)             AS LastOrder
FROM dbo.Orders;

SELECT MIN(cnt) AS FewestOrders, AVG(cnt) AS AverageOrders, MAX(cnt) AS MostOrders
FROM (SELECT COUNT(*) AS cnt FROM dbo.Orders GROUP BY CustomerID) AS c;
GO
