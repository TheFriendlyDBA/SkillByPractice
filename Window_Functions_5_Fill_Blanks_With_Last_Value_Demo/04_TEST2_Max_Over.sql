/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: MAX OVER in two steps. Works on every supported version.
Step one writes the date of the last known price on every row. Step two gives the one price
of each group to all its rows. It reads the table once. In the plan, look for the Sort.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test2;
GO
WITH Marked AS
(
    SELECT ProductID, PriceDate, Price,
           MAX(CASE WHEN Price IS NOT NULL THEN PriceDate END)
               OVER (PARTITION BY ProductID ORDER BY PriceDate
                     ROWS UNBOUNDED PRECEDING) AS KnownDate      -- date of the last known price
    FROM dbo.DailyPrices
)
SELECT ProductID, PriceDate,
       MAX(Price) OVER (PARTITION BY ProductID, KnownDate) AS FilledPrice
INTO #Test2
FROM Marked;
GO
SET STATISTICS IO, TIME OFF;
GO
