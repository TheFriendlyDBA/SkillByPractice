/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 2: when you can't change the query (a vendor app, a report you don't own).
Add computed columns with the SAME expressions the query uses, and index them.
SQL Server matches YEAR(OrderDate) in the query to the computed column, so the
original query seeks without a single change.
Trade-off: an extra index to store and maintain on every insert and update.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SargDemo;
GO

-- Safe to re-run: drop the index and columns if they are already there
IF INDEXPROPERTY(OBJECT_ID('dbo.Orders'), 'IX_Orders_OrderYearMonth', 'IndexID') IS NOT NULL
    DROP INDEX IX_Orders_OrderYearMonth ON dbo.Orders;
IF COL_LENGTH('dbo.Orders', 'OrderYear') IS NOT NULL
    ALTER TABLE dbo.Orders DROP COLUMN OrderYear, OrderMonth;
GO

-- Computed columns: no data is stored in the table, only in the new index
ALTER TABLE dbo.Orders ADD
    OrderYear  AS YEAR(OrderDate),
    OrderMonth AS MONTH(OrderDate);
GO
CREATE INDEX IX_Orders_OrderYearMonth ON dbo.Orders (OrderYear, OrderMonth) INCLUDE (Amount);
GO

SET STATISTICS IO ON;
GO

-- The ORIGINAL query from TEST 1, unchanged
SELECT COUNT(*) AS Orders, SUM(Amount) AS Total
FROM dbo.Orders
WHERE YEAR(OrderDate) = 2025 AND MONTH(OrderDate) = 12;
GO
