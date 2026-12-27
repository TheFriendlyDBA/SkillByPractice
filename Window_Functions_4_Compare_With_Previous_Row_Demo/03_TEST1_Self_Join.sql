/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: self-join. Number the orders, then join each order to the number before it.
The report: longest gap between two orders, and biggest drop in amount, per customer.
In the plan: the table is read twice and numbered twice.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- TEST 1
DROP TABLE IF EXISTS #Test1;
GO
WITH Numbered AS
(
    SELECT CustomerID, OrderDate, Amount,
           ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS rn
    FROM dbo.Orders
)
SELECT cur.CustomerID,
       MAX(DATEDIFF(DAY, prv.OrderDate, cur.OrderDate)) AS LongestGapDays,
       MIN(cur.Amount - prv.Amount)                     AS BiggestDrop
INTO #Test1
FROM Numbered      AS cur
LEFT JOIN Numbered AS prv ON prv.CustomerID = cur.CustomerID AND prv.rn = cur.rn - 1
GROUP BY cur.CustomerID;
GO
SET STATISTICS IO, TIME OFF;
GO
