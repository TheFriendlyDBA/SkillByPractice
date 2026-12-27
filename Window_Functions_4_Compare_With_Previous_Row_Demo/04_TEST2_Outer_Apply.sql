/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: OUTER APPLY with TOP (1). For each order, go and get the order before it.
No matching index yet, so this test takes only customers 900001 to 901000.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- TEST 2, 1,000 customers only
DROP TABLE IF EXISTS #Test2;
GO
SELECT cur.CustomerID,
       MAX(DATEDIFF(DAY, prv.OrderDate, cur.OrderDate)) AS LongestGapDays,
       MIN(cur.Amount - prv.Amount)                     AS BiggestDrop
INTO #Test2
FROM dbo.Orders AS cur
OUTER APPLY
(
    SELECT TOP (1) p.OrderDate, p.Amount
    FROM dbo.Orders AS p
    WHERE p.CustomerID = cur.CustomerID
      AND p.OrderDate <= cur.OrderDate
      AND (p.OrderDate < cur.OrderDate OR p.OrderID < cur.OrderID)   -- same second: lower OrderID
    ORDER BY p.OrderDate DESC, p.OrderID DESC
) AS prv
WHERE cur.CustomerID BETWEEN 900001 AND 901000
GROUP BY cur.CustomerID;
GO
SET STATISTICS IO, TIME OFF;
GO
