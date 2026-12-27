/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: PERCENT_RANK. Equal customers always get the same score. The groups are not equal any more.
PERCENT_RANK goes from 0 to 1. A single last row gets exactly 1, which would be score 11, so we cap it at 10.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test3;
GO
WITH CustomerCounts AS        -- 20 million orders become one row per customer
(
    SELECT CustomerID, COUNT(*) AS OrderCount
    FROM dbo.Orders
    GROUP BY CustomerID
)
SELECT CustomerID, OrderCount,
       CASE WHEN pr = 1 THEN 10 ELSE CAST(FLOOR(pr * 10) AS int) + 1 END AS Score
INTO #Test3
FROM (SELECT CustomerID, OrderCount,
             PERCENT_RANK() OVER (ORDER BY OrderCount DESC) AS pr
      FROM CustomerCounts) AS p;
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT Score, COUNT(*) AS Customers, MIN(OrderCount) AS Fewest, MAX(OrderCount) AS Most
FROM #Test3
GROUP BY Score
ORDER BY Score;
GO
