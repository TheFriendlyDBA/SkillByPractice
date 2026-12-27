/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

AN INDEX SORTED NEWEST FIRST: many systems already have one for "latest order".
The next row in newest-first order IS the previous order. So LEAD with DESC gives the same
answer as LAG, and may use the index without a Sort. Compare the two plans.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

DROP INDEX IF EXISTS IX_Orders1M_Customer_Date ON dbo.Orders1M;
CREATE INDEX IX_Orders1M_Customer_Latest
    ON dbo.Orders1M (CustomerID, OrderDate DESC, OrderID DESC)
    INCLUDE (Amount);
GO

SET STATISTICS IO, TIME ON;
GO

-- 8a. LAG, oldest first
DROP TABLE IF EXISTS #Lag;
GO
WITH WithPrevious AS
(
    SELECT CustomerID, OrderDate, Amount,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate,
           LAG(Amount)    OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevAmount
    FROM dbo.Orders1M
)
SELECT CustomerID,
       MAX(DATEDIFF(DAY, PrevDate, OrderDate)) AS LongestGapDays,
       MIN(Amount - PrevAmount)                AS BiggestDrop
INTO #Lag
FROM WithPrevious
GROUP BY CustomerID;
GO

-- 8b. LEAD, newest first
DROP TABLE IF EXISTS #Lead;
GO
WITH WithPrevious AS
(
    SELECT CustomerID, OrderDate, Amount,
           LEAD(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC, OrderID DESC) AS PrevDate,
           LEAD(Amount)    OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC, OrderID DESC) AS PrevAmount
    FROM dbo.Orders1M
)
SELECT CustomerID,
       MAX(DATEDIFF(DAY, PrevDate, OrderDate)) AS LongestGapDays,
       MIN(Amount - PrevAmount)                AS BiggestDrop
INTO #Lead
FROM WithPrevious
GROUP BY CustomerID;
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT (SELECT COUNT(*) FROM #Lag) AS Lag_Rows, (SELECT COUNT(*) FROM #Lead) AS Lead_Rows,
       (SELECT COUNT(*) FROM (SELECT * FROM #Lag EXCEPT SELECT * FROM #Lead) AS a) AS Different_Rows;
GO
