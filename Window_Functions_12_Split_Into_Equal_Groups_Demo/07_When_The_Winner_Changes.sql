/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: the first 1,000,000 orders, split for 8 workers. OrderID is unique: no ties.
The clustered index is already in OrderID order. In the plan, look which query uses more than one CPU core.
7a. NTILE. 7b. ROW_NUMBER and the count in a variable. 7c. Batches of exactly 50,000 rows: NTILE cannot do this.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result is only a few rows, so the SSMS grid adds almost nothing.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 7a. NTILE
SELECT Worker, COUNT(*) AS Orders, MIN(OrderID) AS FirstOrder, MAX(OrderID) AS LastOrder
FROM (SELECT OrderID, NTILE(8) OVER (ORDER BY OrderID) AS Worker FROM dbo.Orders
      WHERE OrderID <= 1000000) AS x
GROUP BY Worker
ORDER BY Worker;
GO

-- 7b. ROW_NUMBER maths
DECLARE @Rows bigint = (SELECT COUNT_BIG(*) FROM dbo.Orders WHERE OrderID <= 1000000);

SELECT Worker, COUNT(*) AS Orders, MIN(OrderID) AS FirstOrder, MAX(OrderID) AS LastOrder
FROM (SELECT OrderID, (ROW_NUMBER() OVER (ORDER BY OrderID) - 1) * 8 / @Rows + 1 AS Worker FROM dbo.Orders
      WHERE OrderID <= 1000000) AS x
GROUP BY Worker
ORDER BY Worker;
GO

-- 7c. A fixed size: 50,000 rows in every batch
SELECT BatchNo, COUNT(*) AS Orders, MIN(OrderID) AS FirstOrder, MAX(OrderID) AS LastOrder
FROM (SELECT OrderID, (ROW_NUMBER() OVER (ORDER BY OrderID) - 1) / 50000 + 1 AS BatchNo FROM dbo.Orders
      WHERE OrderID <= 1000000) AS x
GROUP BY BatchNo
ORDER BY BatchNo;
GO
SET STATISTICS IO, TIME OFF;
GO
