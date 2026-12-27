/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCE: batch mode, and an index that makes the default query slower.
Since 2019, Enterprise and Developer edition can work on many rows at once: batch mode.
SQL Server 2017 and Standard edition work row by row here.
With our index, SQL Server also chooses the row by row plan: the index already has the order.
ROWS works well with that plan. The default is very slow. The optimizer sees almost the same cost.
INDEX(1) in the tests below means: read the table, ignore our index.
7a. TEST 3 again, without our index. Compare the time with TEST 3.
7b. The same, with batch mode switched off: what 2017 and Standard edition do.
7c. The default query on all 20 million orders, without our index.
Fast or slow, the default totals are still wrong when two orders share a second.
Run it twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 7a. The default query on the slice, without our index: batch mode
DROP TABLE IF EXISTS #Test3;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate) AS RunningTotal
INTO #Test3
FROM dbo.Orders WITH (INDEX(1))
WHERE CustomerID <= 2400;
GO

-- 7b. The same, row by row. Skip 7b on SQL Server 2017: it does not know this hint, and always works row by row here.
DROP TABLE IF EXISTS #Test3;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate) AS RunningTotal
INTO #Test3
FROM dbo.Orders WITH (INDEX(1))
WHERE CustomerID <= 2400
OPTION (USE HINT('DISALLOW_BATCH_MODE'));
GO

-- 7c. All 20 million orders, without our index: batch mode
DROP TABLE IF EXISTS #Test3;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate) AS RunningTotal
INTO #Test3
FROM dbo.Orders WITH (INDEX(1));
GO
SET STATISTICS IO, TIME OFF;
GO
