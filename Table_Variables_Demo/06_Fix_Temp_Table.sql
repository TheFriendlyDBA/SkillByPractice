/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 1: use a temp table instead of a table variable.

Why it works: a temp table has statistics, so the optimizer sees how many rows it
holds. When the row count changes a lot between runs, the statistics are updated and
the statement is recompiled, so 10 rows and 50,000 rows each get a plan that fits.

Trade-off: a few recompiles when the row count jumps. That is cheap next to a plan
that is wrong by 50,000 rows.

Requires: 01_Setup_Database.sql.
STEP 1 creates the procedure and runs the small call. Turn on the actual plan
(Ctrl+M) before STEP 2.
*****************************************************************************************/

USE OrderPickDemo;
GO

-- STEP 1: create the procedure, then run the small call first (same order as TEST 3).
CREATE OR ALTER PROCEDURE dbo.usp_LateOrdersReport_TempTable
    @MinDaysLate int
AS
BEGIN
    SET NOCOUNT ON;

    CREATE TABLE #LateOrders (OrderID int NOT NULL PRIMARY KEY);    -- was: DECLARE @LateOrders TABLE

    INSERT #LateOrders (OrderID)
    SELECT o.OrderID
    FROM dbo.Orders AS o
    WHERE o.ShippedDate IS NULL
      AND o.DueDate <= DATEADD(DAY, -@MinDaysLate, '2026-12-01');

    SELECT  ol.ProductID,
            COUNT(*)                        AS LateLines,
            SUM(ol.Quantity)                AS Units,
            SUM(ol.Quantity * ol.UnitPrice) AS LateValue,
            MAX(ol.PickNotes)               AS LastPickNote
    FROM #LateOrders AS lo
    JOIN dbo.OrderLines AS ol
      ON ol.OrderID = lo.OrderID
    GROUP BY ol.ProductID
    ORDER BY ol.ProductID;
END
GO

EXEC dbo.usp_LateOrdersReport_TempTable @MinDaysLate = 60;     -- 10 late orders
GO

-- STEP 2: the big call.
SET STATISTICS IO, TIME ON;
EXEC dbo.usp_LateOrdersReport_TempTable @MinDaysLate = 1;      -- 50,000 late orders
SET STATISTICS IO, TIME OFF;
GO
