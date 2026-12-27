/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: NTILE, with CustomerID as the tiebreaker. Equal groups, but equal customers can be split.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test1;
GO
WITH CustomerCounts AS        -- 20 million orders become one row per customer
(
    SELECT CustomerID, COUNT(*) AS OrderCount
    FROM dbo.Orders
    GROUP BY CustomerID
)
SELECT CustomerID, OrderCount,
       NTILE(10) OVER (ORDER BY OrderCount DESC, CustomerID) AS Score
INTO #Test1
FROM CustomerCounts;
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT Score, COUNT(*) AS Customers, MIN(OrderCount) AS Fewest, MAX(OrderCount) AS Most
FROM #Test1
GROUP BY Score
ORDER BY Score;
GO
