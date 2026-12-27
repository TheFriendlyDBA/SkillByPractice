/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: same question, but the latest order of every STORE.
Customers: about 950,000 groups with about 20 orders each.
Stores:    200 groups with about 100,000 orders each.
7a. CROSS APPLY: 200 quick lookups.
7b. ROW_NUMBER: still has to number all 20 million orders.
Simple rule: a few big groups and the right index, CROSS APPLY wins easily.
Many small groups: it is close, so test it, and compare CPU time as well as elapsed time.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan. Create the index only once.
Collecting the plan slows the query down, in our lab by up to about 60 times.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

CREATE INDEX IX_Orders_Store_Latest
    ON dbo.Orders (StoreID, OrderDate DESC, OrderID DESC)
    INCLUDE (Amount);
GO
CREATE TABLE dbo.Stores (StoreID int NOT NULL CONSTRAINT PK_Stores PRIMARY KEY);
INSERT dbo.Stores SELECT DISTINCT StoreID FROM dbo.Orders;
GO

SET STATISTICS IO, TIME ON;
GO

-- 7a. CROSS APPLY with TOP (1)
DROP TABLE IF EXISTS #Test2;
GO
SELECT s.StoreID, x.OrderID, x.OrderDate, x.Amount
INTO #Test2
FROM dbo.Stores AS s
CROSS APPLY
(
    SELECT TOP (1) o.OrderID, o.OrderDate, o.Amount
    FROM dbo.Orders AS o
    WHERE o.StoreID = s.StoreID
    ORDER BY o.OrderDate DESC, o.OrderID DESC  -- OrderID is the tiebreaker
) AS x;
GO

-- 7b. ROW_NUMBER
DROP TABLE IF EXISTS #Test3;
GO
WITH Numbered AS
(
    SELECT StoreID, OrderID, OrderDate, Amount,
           ROW_NUMBER() OVER (PARTITION BY StoreID
                              ORDER BY OrderDate DESC, OrderID DESC) AS rn   -- OrderID is the tiebreaker
    FROM dbo.Orders
)
SELECT StoreID, OrderID, OrderDate, Amount
INTO #Test3
FROM Numbered
WHERE rn = 1;
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT (SELECT COUNT(*) FROM #Test2) AS Test2_Rows,
       (SELECT COUNT(*) FROM #Test3) AS Test3_Rows,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test2 EXCEPT SELECT * FROM #Test3) AS b) AS In2_Not3;
GO
