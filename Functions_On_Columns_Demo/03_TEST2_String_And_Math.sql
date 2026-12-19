/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: functions and maths on text and number columns.
Problem:  LEFT(), ISNULL() and arithmetic on the column hide it from its index.
Symptoms: Index Scan and high reads for a handful of rows.
Solution: leave the column alone: LIKE 'abc%', a plain comparison, move the maths
          to the other side. A leading wildcard (LIKE '%abc') still scans.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SargDemo;
GO
SET STATISTICS IO ON;
GO

-- 2a. LEFT() on Email: scan
SELECT CustomerID, Email
FROM dbo.Customers
WHERE LEFT(Email, 7) = 'zoe.104';
GO

-- 2b. LIKE with the wildcard at the end: seek
SELECT CustomerID, Email
FROM dbo.Customers
WHERE Email LIKE 'zoe.104%';
GO

-- 2c. LIKE with the wildcard at the start: scan (there is no "start" to seek to)
SELECT CustomerID, Email
FROM dbo.Customers
WHERE Email LIKE '%104@example.com';
GO

-- 2d. ISNULL() on ShipCode: scan
SELECT OrderID, ShipCode
FROM dbo.Orders
WHERE ISNULL(ShipCode, '') = 'X12';
GO

-- 2e. Plain comparison (NULLs never equal 'X12' anyway): seek
SELECT OrderID, ShipCode
FROM dbo.Orders
WHERE ShipCode = 'X12';
GO

-- 2f. Maths on the column: scan
SELECT OrderID, Amount
FROM dbo.Orders
WHERE Amount * 1.1 > 10989;
GO

-- 2g. Maths on the value instead: seek
SELECT OrderID, Amount
FROM dbo.Orders
WHERE Amount > 10989 / 1.1;
GO
