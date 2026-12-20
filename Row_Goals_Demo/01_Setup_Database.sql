/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the RowGoalDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database.

Data:
  dbo.Orders  1,000,000 orders, OrderID 1 to 1,000,000 (the clustered key, oldest first).
              1,000 customers, exactly 1,000 orders each (0.1% each).
              Customers 1 to 999 have ordered all along: their orders are spread evenly
              through the whole table.
              Customer 1000 is new: all 1,000 of its orders are the newest 1,000 rows,
              at the very end of the table.
Indexes: one on CustomerID, one on OrderDate. Statistics are exact (full scan),
         so every customer is estimated at 1,000 rows.
Feedback features (SQL Server 2017+) are turned off so every run behaves like the first run,
and MAXDOP is 1 so plans are simple to read.
Takes about 20-40 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('RowGoalDemo') IS NOT NULL
BEGIN
    ALTER DATABASE RowGoalDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE RowGoalDemo;
END
GO

CREATE DATABASE RowGoalDemo;
GO
ALTER DATABASE RowGoalDemo SET RECOVERY SIMPLE;
GO

USE RowGoalDemo;
GO

-- Newer versions can learn from a bad run and change the next one.
-- Turned off here so the demo shows what the optimizer does on its own, every time.
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_ON_ROWSTORE = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK = OFF;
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

-- 1,000,000 orders, oldest first.
-- Rows 1 to 999,000: customers 1 to 999 take turns (1, 2, 3 ... 999, 1, 2, 3 ...).
-- Rows 999,001 to 1,000,000: all customer 1000 (a new customer, only recent orders).
WITH n AS
(
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT dbo.Orders WITH (TABLOCK) (OrderID, CustomerID, OrderDate, Amount, Status, Notes)
SELECT n.i,
       CASE WHEN n.i <= 999000 THEN (n.i - 1) % 999 + 1 ELSE 1000 END,
       DATEADD(MINUTE, n.i * 5, '2017-01-01'),
       CAST(10 + n.i % 490 AS decimal(10,2)),
       CASE n.i % 20 WHEN 0 THEN 'Returned' ELSE 'Shipped' END,
       'Order notes'
FROM n;
GO

CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
CREATE INDEX IX_Orders_OrderDate  ON dbo.Orders (OrderDate);
UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
GO

SELECT COUNT(*) AS Orders,
       COUNT(DISTINCT CustomerID) AS Customers,
       SUM(CASE WHEN CustomerID = 1    THEN 1 ELSE 0 END) AS Customer1_Orders,
       SUM(CASE WHEN CustomerID = 1000 THEN 1 ELSE 0 END) AS Customer1000_Orders,
       MIN(CASE WHEN CustomerID = 1000 THEN OrderID END)  AS Customer1000_FirstOrderID
FROM dbo.Orders;
GO

-- Start the demo with an empty plan cache for this database only
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
