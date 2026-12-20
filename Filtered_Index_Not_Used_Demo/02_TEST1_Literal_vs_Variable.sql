/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: the same query with a literal and with a variable.
The query: the open orders, oldest first, with the customer's name (the app's "open orders" screen).
Problem:  a filtered index only holds rows that match its WHERE clause (Status = 'Open').
          SQL Server may use it only when it is SURE the query asks for those rows.
          A literal 'Open' proves it. A variable could hold any value, so the plan can't rely on it.
Symptoms: 1a (literal): scan of the small filtered index on Orders: 1,000 rows, a handful of pages.
          1b (variable): scan of the whole Orders table (1,000,000 rows), about 30,000 reads,
          and warnings on the SELECT operator: UnmatchedIndexes, and an excessive memory grant
          (a variable is guessed at one third of the rows: 333,333).
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE FilteredIndexDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 1a. Open orders, oldest first. The status is a literal.
SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.Status = 'Open'
ORDER BY o.OrderDate;
GO

-- 1b. The same query. The status comes from a variable.
DECLARE @Status varchar(10) = 'Open';

SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.Status = @Status
ORDER BY o.OrderDate;
GO
