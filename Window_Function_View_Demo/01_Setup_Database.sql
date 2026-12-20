/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the WindowViewDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database.

Data:
  dbo.Orders     200,000 orders, OrderID 1 to 200,000 (the clustered key, oldest first).
                 2,000 customers, exactly 100 orders each.
                 50 stores, exactly 4,000 orders each. Every customer orders at every store.
  dbo.Customers  2,000 customers. 20 of them (1%) are VIP (CustomerID 100, 200, 300 ...).
Indexes: one on CustomerID, one on StoreID. Statistics are exact (full scan).
View:    dbo.CustomerOrderHistory numbers each customer's orders, newest first
         (ROW_NUMBER) and adds the customer's lifetime total (SUM), both
         PARTITION BY CustomerID.
MAXDOP is 1 so plans are simple to read. Feedback features and batch mode on rowstore
(SQL Server 2019+) are turned off so every run behaves like the first run.
Older versions don't know some of those settings: that line errors, the rest still runs.
Takes about 10 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('WindowViewDemo') IS NOT NULL
BEGIN
    ALTER DATABASE WindowViewDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE WindowViewDemo;
END
GO

CREATE DATABASE WindowViewDemo;
GO
ALTER DATABASE WindowViewDemo SET RECOVERY SIMPLE;
GO

USE WindowViewDemo;
GO

-- One thread keeps the plans simple to read
ALTER DATABASE SCOPED CONFIGURATION SET MAXDOP = 1;
GO
-- Newer versions can learn from a bad run and change the next one.
-- Turned off here so the demo shows what the optimizer does on its own, every time.
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_ON_ROWSTORE = OFF;
GO
ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK = OFF;   -- SQL Server 2022+
GO

CREATE TABLE dbo.Orders
(
    OrderID    int           NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID int           NOT NULL,
    StoreID    int           NOT NULL,
    OrderDate  datetime2(0)  NOT NULL,
    Amount     decimal(10,2) NOT NULL,
    Notes      char(200)     NOT NULL DEFAULT ''   -- makes each row wide, like a real table
);
GO

-- 200,000 orders, oldest first.
-- Customers 1 to 2,000 take turns (1, 2, 3 ... 2,000, 1, 2, 3 ...): 100 orders each.
-- Each pass through all customers happens at one store, stores 1 to 50 then 1 to 50 again,
-- so every customer has 2 orders at every store, and every store has 4,000 orders.
WITH n AS
(
    SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT dbo.Orders WITH (TABLOCK) (OrderID, CustomerID, StoreID, OrderDate, Amount, Notes)
SELECT n.i,
       (n.i - 1) % 2000 + 1,
       ((n.i - 1) / 2000) % 50 + 1,
       DATEADD(MINUTE, n.i * 5, '2025-01-01'),
       CAST(10 + (n.i * 37) % 490 AS decimal(10,2)),
       'Order notes'
FROM n;
GO

CREATE TABLE dbo.Customers
(
    CustomerID   int         NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    CustomerName varchar(50) NOT NULL,
    Tier         varchar(10) NOT NULL
);
INSERT dbo.Customers (CustomerID, CustomerName, Tier)
SELECT CustomerID,
       CONCAT('Customer ', CustomerID),
       CASE WHEN CustomerID % 100 = 0 THEN 'VIP' ELSE 'Standard' END
FROM (SELECT DISTINCT CustomerID FROM dbo.Orders) AS c;
CREATE INDEX IX_Customers_Tier ON dbo.Customers (Tier);
GO

CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
CREATE INDEX IX_Orders_StoreID    ON dbo.Orders (StoreID);
UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
UPDATE STATISTICS dbo.Customers WITH FULLSCAN;
GO

-- The view: every order, with its place in the customer's history and the customer's total.
CREATE VIEW dbo.CustomerOrderHistory
AS
SELECT  OrderID,
        CustomerID,
        StoreID,
        OrderDate,
        Amount,
        ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC) AS OrderNo_NewestFirst,
        SUM(Amount)  OVER (PARTITION BY CustomerID)                         AS CustomerTotal
FROM dbo.Orders;
GO

SELECT COUNT(*)                   AS Orders,
       COUNT(DISTINCT CustomerID) AS Customers,
       COUNT(DISTINCT StoreID)    AS Stores,
       SUM(CASE WHEN CustomerID = 42 THEN 1 ELSE 0 END) AS Customer42_Orders,
       SUM(CASE WHEN StoreID = 7     THEN 1 ELSE 0 END) AS Store7_Orders,
       (SELECT COUNT(*) FROM dbo.Customers WHERE Tier = 'VIP') AS VIP_Customers
FROM dbo.Orders;
GO

-- Start the demo with an empty plan cache for this database only
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
