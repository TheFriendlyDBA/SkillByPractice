/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 1: rewrite the WHERE clause so the column stands alone.
Rule of thumb: do the work on the VALUE side, never on the COLUMN side.
Each query below returns exactly the same rows as the one in its comment, with an
Index Seek instead of an Index Scan.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SargDemo;
GO
SET STATISTICS IO ON;
GO

-- Was: WHERE YEAR(OrderDate) = 2025 AND MONTH(OrderDate) = 12
SELECT COUNT(*) AS Orders, SUM(Amount) AS Total
FROM dbo.Orders
WHERE OrderDate >= '2025-12-01' AND OrderDate < '2026-01-01';

-- Was: WHERE LEFT(Email, 7) = 'zoe.104'
SELECT CustomerID, Email
FROM dbo.Customers
WHERE Email LIKE 'zoe.104%';

-- Was: WHERE ISNULL(ShipCode, '') = 'X12'
SELECT OrderID, ShipCode
FROM dbo.Orders
WHERE ShipCode = 'X12';

-- Was: WHERE Amount * 1.1 > 10989
SELECT OrderID, Amount
FROM dbo.Orders
WHERE Amount > 10989 / 1.1;

-- Was: an nvarchar parameter against a varchar column
DECLARE @Email varchar(100) = 'zoe.104@example.com';
SELECT CustomerID, Email
FROM dbo.Customers
WHERE Email = @Email;
GO
