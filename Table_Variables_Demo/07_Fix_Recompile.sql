/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 2: keep the table variable, add OPTION (RECOMPILE) to the statement that reads it.

Why it works: the statement is compiled at run time, after the table variable is
filled, so the optimizer sees the real row count every time (on every version,
including SQL Server 2017).

Trade-off: the statement compiles on every run. Fine for a report that runs a few
times an hour; think twice for a query that runs thousands of times a minute.
Note: a table variable still has no column statistics, so filters ON its columns
are still guessed. The row count is right, the details inside are not.

Requires: 01_Setup_Database.sql.
STEP 1 creates the procedure and runs the small call. Turn on the actual plan
(Ctrl+M) before STEP 2.
*****************************************************************************************/

USE OrderPickDemo;
GO

-- STEP 1: create the procedure, then run the small call first (same order as TEST 3).
CREATE OR ALTER PROCEDURE dbo.usp_LateOrdersReport_Recompile
    @MinDaysLate int
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @LateOrders TABLE (OrderID int NOT NULL PRIMARY KEY);

    INSERT @LateOrders (OrderID)
    SELECT o.OrderID
    FROM dbo.Orders AS o
    WHERE o.ShippedDate IS NULL
      AND o.DueDate <= DATEADD(DAY, -@MinDaysLate, '2026-12-01');

    SELECT  ol.ProductID,
            COUNT(*)                        AS LateLines,
            SUM(ol.Quantity)                AS Units,
            SUM(ol.Quantity * ol.UnitPrice) AS LateValue,
            MAX(ol.PickNotes)               AS LastPickNote
    FROM @LateOrders AS lo
    JOIN dbo.OrderLines AS ol
      ON ol.OrderID = lo.OrderID
    GROUP BY ol.ProductID
    ORDER BY ol.ProductID
    OPTION (RECOMPILE);                                             -- the only change
END
GO

EXEC dbo.usp_LateOrdersReport_Recompile @MinDaysLate = 60;     -- 10 late orders
GO

-- STEP 2: the big call.
SET STATISTICS IO, TIME ON;
EXEC dbo.usp_LateOrdersReport_Recompile @MinDaysLate = 1;      -- 50,000 late orders
SET STATISTICS IO, TIME OFF;
GO
