/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP for this video. Needs the SalesLab database. If you do not have it, run file 01 first.
WARNING: file 01 drops and recreates SalesLab. If you already have it, run only this file.
Makes dbo.CustomerOrders: one row per customer, with the number of orders.
Index needed by TEST 1 to 3: IX_Orders_CustomerID on dbo.Orders (file 01 makes it).
*****************************************************************************************/

USE SalesLab;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('dbo.Orders') AND name = 'IX_Orders_CustomerID')
    CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
GO

DROP TABLE IF EXISTS dbo.CustomerOrders;
GO
CREATE TABLE dbo.CustomerOrders
(
    CustomerID int           NOT NULL CONSTRAINT PK_CustomerOrders PRIMARY KEY CLUSTERED,
    OrderCount int           NOT NULL,
    TotalSpent decimal(14,2) NOT NULL
);
INSERT dbo.CustomerOrders WITH (TABLOCK) (CustomerID, OrderCount, TotalSpent)
SELECT CustomerID, COUNT(*), SUM(Amount)
FROM dbo.Orders
GROUP BY CustomerID;
GO

SELECT COUNT(*) AS Customers, COUNT(DISTINCT OrderCount) AS DifferentCounts,
       MIN(OrderCount) AS Fewest, MAX(OrderCount) AS Most
FROM dbo.CustomerOrders;
GO
