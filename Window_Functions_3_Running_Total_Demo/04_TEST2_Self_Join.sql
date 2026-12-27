/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: join the table to itself. For every order, find all earlier orders of the same
customer and add them up.
Correct, but the work explodes: a customer with 10 orders needs 55 additions,
a customer with 20,000 orders needs 200 million.
Same slice as TEST 1: the 2,400 best customers.
Run it twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test2;
GO
SELECT o.CustomerID, o.OrderID, SUM(p.Amount) AS RunningTotal
INTO #Test2
FROM dbo.Orders AS o
JOIN dbo.Orders AS p                                  -- p = this order and all earlier ones
  ON  p.CustomerID = o.CustomerID
  AND (p.OrderDate < o.OrderDate
       OR (p.OrderDate = o.OrderDate AND p.OrderID <= o.OrderID))
WHERE o.CustomerID <= 2400
GROUP BY o.CustomerID, o.OrderID;
GO
SET STATISTICS IO, TIME OFF;
GO
