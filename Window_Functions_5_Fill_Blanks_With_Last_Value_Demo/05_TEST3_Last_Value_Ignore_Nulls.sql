/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: LAST_VALUE with IGNORE NULLS. SQL Server 2022 and later.
One read, one window. In the plan, check if there is a Sort.
5a. All 20 million rows.
5b. The same 500 products (1 million rows) as TEST 1, to compare the two.
5c. The same copy without filling anything: how much of the time is only writing the temp table? (every version)
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 5a. The whole table, 20 million rows
DROP TABLE IF EXISTS #Test3;
GO
SELECT ProductID, PriceDate,
       LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                            ORDER BY PriceDate
                                            ROWS UNBOUNDED PRECEDING) AS FilledPrice
INTO #Test3
FROM dbo.DailyPrices;
GO

-- 5b. 500 products, 1 million rows
DROP TABLE IF EXISTS #Test3;
GO
SELECT ProductID, PriceDate,
       LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                            ORDER BY PriceDate
                                            ROWS UNBOUNDED PRECEDING) AS FilledPrice
INTO #Test3
FROM dbo.DailyPrices
WHERE ProductID <= 500;
GO

-- 5c. Only copy the 20 million rows, the blanks stay blank
DROP TABLE IF EXISTS #Copy;
GO
SELECT ProductID, PriceDate, Price
INTO #Copy
FROM dbo.DailyPrices;
GO
SET STATISTICS IO, TIME OFF;
GO
