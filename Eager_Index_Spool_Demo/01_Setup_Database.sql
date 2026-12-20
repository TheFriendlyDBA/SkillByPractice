/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the SpoolDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database.

Data:
  dbo.Customers  50,000 customers in 5 regions, 10,000 per region.
  dbo.Orders     1,000,000 orders, 20 per customer, clustered on OrderID only.
                 There is NO index on Orders.CustomerID. That is the whole problem.
Feedback features (SQL Server 2017+) are turned off so every run behaves like the first run.
Parallelism is left at the server setting: TEST 3 needs a parallel plan.
Takes about 20-40 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('SpoolDemo') IS NOT NULL
BEGIN
    ALTER DATABASE SpoolDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SpoolDemo;
END
GO

CREATE DATABASE SpoolDemo;
GO
ALTER DATABASE SpoolDemo SET RECOVERY SIMPLE;
GO

USE SpoolDemo;
GO

-- Newer versions can learn from a bad run and change the next one.
-- Turned off here so the demo shows what the optimizer does on its own, every time.
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_ON_ROWSTORE = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET DOP_FEEDBACK = OFF;
GO

CREATE TABLE dbo.Customers
(
    CustomerID int         NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    FullName   varchar(60) NOT NULL,
    Region     varchar(10) NOT NULL
);

CREATE TABLE dbo.Orders
(
    OrderID    int          NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID int          NOT NULL,
    OrderDate  datetime2(0) NOT NULL,
    Amount     decimal(9,2) NOT NULL,
    Status     varchar(10)  NOT NULL,
    Notes      char(400)    NOT NULL DEFAULT ''   -- makes each row wide, like a real table
);
GO

-- 50,000 customers, 10,000 in each region
WITH n AS
(
    SELECT TOP (50000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT dbo.Customers (CustomerID, FullName, Region)
SELECT i,
       'Customer ' + CAST(i AS varchar(10)),
       CHOOSE(i % 5 + 1, 'North', 'South', 'East', 'West', 'Central')
FROM n;
GO

-- 1,000,000 orders, 20 per customer, spread through the whole table
WITH n AS
(
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT dbo.Orders WITH (TABLOCK) (OrderID, CustomerID, OrderDate, Amount, Status, Notes)
SELECT i,
       (i - 1) % 50000 + 1,
       DATEADD(MINUTE, i * 3, '2023-01-01'),
       CAST(ABS(CHECKSUM(NEWID())) % 100000 AS decimal(9,2)) / 100,
       CHOOSE(i % 3 + 1, 'Shipped', 'Open', 'Returned'),
       'Order notes'
FROM n;
GO

UPDATE STATISTICS dbo.Customers WITH FULLSCAN;
UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
GO

SELECT (SELECT COUNT(*) FROM dbo.Customers)                       AS Customers,
       (SELECT COUNT(*) FROM dbo.Customers WHERE Region = 'West') AS WestCustomers,
       (SELECT COUNT(*) FROM dbo.Orders)                          AS Orders,
       (SELECT used_page_count FROM sys.dm_db_partition_stats
        WHERE object_id = OBJECT_ID('dbo.Orders') AND index_id = 1) AS OrdersPages;
GO

-- Start the demo with an empty plan cache for this database only
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
