/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP, part 2: the indexes this video needs. Run 01_Setup_Database.sql first
(or skip it when you still have SalesLab from an earlier video).
Every test gets the same index, so the comparison is fair:
  the customer, then the order of the running total, then the amount.
The index from Video 1 sorts the dates newest first. We drop it here, so that
SQL Server cannot choose it.
*****************************************************************************************/

USE SalesLab;
GO

DROP INDEX IF EXISTS IX_Orders_Customer_Latest ON dbo.Orders;
DROP INDEX IF EXISTS IX_Orders_Customer_Date   ON dbo.Orders;
GO
CREATE INDEX IX_Orders_Customer_Date
    ON dbo.Orders (CustomerID, OrderDate, OrderID)
    INCLUDE (Amount);
GO

-- What we work with: all orders, and the slice for the slow tests
SELECT COUNT(*) AS AllOrders,
       SUM(CASE WHEN CustomerID <= 2400 THEN 1 ELSE 0 END) AS OrdersInSlice,
       SUM(CASE WHEN CustomerID = 1 THEN 1 ELSE 0 END)     AS OrdersOfCustomer1
FROM dbo.Orders;

SELECT i.name AS IndexName, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE p.object_id = OBJECT_ID('dbo.Orders')
GROUP BY i.name;
GO
