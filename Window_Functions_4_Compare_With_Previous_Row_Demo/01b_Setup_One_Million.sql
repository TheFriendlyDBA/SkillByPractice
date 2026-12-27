/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP, part 2: dbo.Orders1M, about 1 million orders for the smaller tests (files 07 to 10).
It holds all orders of customers 1 to 2400. dbo.Orders is only read.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.Orders1M;
GO
CREATE TABLE dbo.Orders1M
(
    OrderID     int           NOT NULL CONSTRAINT PK_Orders1M PRIMARY KEY CLUSTERED,
    CustomerID  int           NOT NULL,
    StoreID     int           NOT NULL,
    OrderDate   datetime2(0)  NOT NULL,
    Amount      decimal(10,2) NOT NULL,
    ShipAddress varchar(100)  NOT NULL
);
GO
INSERT dbo.Orders1M WITH (TABLOCK) (OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress)
SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress
FROM dbo.Orders
WHERE CustomerID <= 2400
ORDER BY OrderID;
CREATE INDEX IX_Orders1M_CustomerID ON dbo.Orders1M (CustomerID);
UPDATE STATISTICS dbo.Orders1M WITH FULLSCAN;
GO
SELECT COUNT(*) AS Orders, COUNT(DISTINCT CustomerID) AS Customers FROM dbo.Orders1M;
GO
