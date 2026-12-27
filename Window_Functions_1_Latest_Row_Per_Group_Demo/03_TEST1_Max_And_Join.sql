/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: MAX and join back. Find the latest date, then the highest OrderID on that date.
Correct, but it has to read the Orders table more than once.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
Collecting the plan slows the query down, in our lab by up to about 60 times.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test1;
GO
WITH LastDate AS
(
    SELECT CustomerID, MAX(OrderDate) AS LatestDate
    FROM dbo.Orders
    GROUP BY CustomerID
),
LastOrder AS                                   -- the tiebreaker: highest OrderID on that date
(
    SELECT MAX(o.OrderID) AS OrderID
    FROM dbo.Orders AS o
    JOIN LastDate   AS d ON d.CustomerID = o.CustomerID AND d.LatestDate = o.OrderDate
    GROUP BY o.CustomerID
)
SELECT o.CustomerID, o.OrderID, o.OrderDate, o.Amount
INTO #Test1
FROM LastOrder  AS l
JOIN dbo.Orders AS o ON o.OrderID = l.OrderID;
GO
SET STATISTICS IO, TIME OFF;
GO
