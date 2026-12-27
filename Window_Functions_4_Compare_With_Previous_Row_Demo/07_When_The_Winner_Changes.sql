/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: only the orders of one day need their previous order.
LAG must read every order first, because the date filter has to stay outside.
OUTER APPLY only looks up the orders of that day.
Runs on dbo.Orders1M, about 1 million orders (file 01b).
Needs an index on customer and date, and one that finds the day.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

CREATE INDEX IX_Orders1M_Customer_Date
    ON dbo.Orders1M (CustomerID, OrderDate, OrderID)
    INCLUDE (Amount);
CREATE INDEX IX_Orders1M_OrderDate
    ON dbo.Orders1M (OrderDate)
    INCLUDE (CustomerID, Amount);
GO

SET STATISTICS IO, TIME ON;
GO

-- 7a. LAG, then the filter
DROP TABLE IF EXISTS #DayLag;
GO
WITH WithPrevious AS
(
    SELECT CustomerID, OrderID, OrderDate, Amount,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
    FROM dbo.Orders1M
)
SELECT CustomerID, OrderID, OrderDate, Amount, PrevDate
INTO #DayLag
FROM WithPrevious
WHERE OrderDate >= '2025-12-01' AND OrderDate < '2025-12-02';
GO

-- 7b. OUTER APPLY
DROP TABLE IF EXISTS #DayApply;
GO
SELECT cur.CustomerID, cur.OrderID, cur.OrderDate, cur.Amount, prv.OrderDate AS PrevDate
INTO #DayApply
FROM dbo.Orders1M AS cur
OUTER APPLY
(
    SELECT TOP (1) p.OrderDate
    FROM dbo.Orders1M AS p
    WHERE p.CustomerID = cur.CustomerID
      AND p.OrderDate <= cur.OrderDate
      AND (p.OrderDate < cur.OrderDate OR p.OrderID < cur.OrderID)
    ORDER BY p.OrderDate DESC, p.OrderID DESC
) AS prv
WHERE cur.OrderDate >= '2025-12-01' AND cur.OrderDate < '2025-12-02';
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT (SELECT COUNT(*) FROM #DayLag) AS Lag_Rows, (SELECT COUNT(*) FROM #DayApply) AS Apply_Rows,
       (SELECT COUNT(*) FROM (SELECT * FROM #DayLag EXCEPT SELECT * FROM #DayApply) AS a) AS Different_Rows;
GO
