/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the FilteredIndexDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database.

Data:
  dbo.Customers  5,000 customers.
  dbo.Orders  1,000,000 orders, OrderID 1 to 1,000,000 (the clustered key).
              Status: 1,000 'Open' (0.1%), 20,000 'Cancelled' (2%), the rest 'Shipped'.
              Every row is wide (a 200-byte Notes column), like a real table.
Index:  IX_Orders_Open, a FILTERED index: only the 1,000 open orders.
        Key OrderDate, INCLUDE CustomerID and Amount. Status is NOT in the index (on purpose, TEST 3).
Feedback features (SQL Server 2017+) and parameter sensitive plans (2022+) are turned off so
every run behaves like the first run, and MAXDOP is 1 so plans are simple to read.
Takes about 20-40 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('FilteredIndexDemo') IS NOT NULL
BEGIN
    ALTER DATABASE FilteredIndexDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE FilteredIndexDemo;
END
GO

CREATE DATABASE FilteredIndexDemo;
GO
ALTER DATABASE FilteredIndexDemo SET RECOVERY SIMPLE;
GO

USE FilteredIndexDemo;
GO

-- Newer versions can learn from a bad run and change the next one.
-- Turned off here so the demo shows what the optimizer does on its own, every time.
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_ON_ROWSTORE = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = OFF;
-- One thread keeps the plans simple to read
ALTER DATABASE SCOPED CONFIGURATION SET MAXDOP = 1;
GO

CREATE TABLE dbo.Orders
(
    OrderID    int           NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID int           NOT NULL,
    OrderDate  datetime2(0)  NOT NULL,
    Amount     decimal(10,2) NOT NULL,
    Status     varchar(10)   NOT NULL,
    Notes      char(200)     NOT NULL DEFAULT ''   -- makes each row wide, like a real table
);
GO

CREATE TABLE dbo.Customers
(
    CustomerID   int         NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    CustomerName varchar(50) NOT NULL
);
GO

-- 5,000 customers
INSERT dbo.Customers (CustomerID, CustomerName)
SELECT TOP (5000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)),
       'Customer ' + CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS varchar(10))
FROM sys.all_objects a CROSS JOIN sys.all_objects b;
GO

-- 1,000,000 orders. Every 1,000th order is still open; every 50th is cancelled.
WITH n AS
(
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT dbo.Orders WITH (TABLOCK) (OrderID, CustomerID, OrderDate, Amount, Status, Notes)
SELECT n.i,
       (n.i - 1) % 5000 + 1,
       DATEADD(MINUTE, n.i * 5, '2017-01-01'),
       CAST(10 + n.i % 490 AS decimal(10,2)),
       CASE WHEN n.i % 1000 = 0 THEN 'Open'
            WHEN n.i % 50   = 7 THEN 'Cancelled'
            ELSE 'Shipped' END,
       'Order notes'
FROM n;
GO

-- The filtered index: only the open orders (1,000 of 1,000,000 rows)
CREATE INDEX IX_Orders_Open
    ON dbo.Orders (OrderDate)
    INCLUDE (CustomerID, Amount)
    WHERE Status = 'Open';
UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
GO

SELECT Status, COUNT(*) AS Orders
FROM dbo.Orders
GROUP BY Status
ORDER BY Orders;
GO

-- Start the demo with an empty plan cache for this database only
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
