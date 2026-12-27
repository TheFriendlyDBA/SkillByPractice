/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: three requests that sound like a running total.
8a. One line per day. Slow way: a running total on every order, then keep one row per day.
8b. Better: GROUP BY the day first, then the running total over a few thousand days.
8c. Only the total of today, one row per customer. Slow way: running total, keep the last row.
8d. Better: a plain GROUP BY.
8e. The total has a rule: at 500 the customer gets a voucher, and starts again at zero.
    Each total depends on the one before it. SUM OVER cannot do that. A cursor can.
Run it twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
For 8e, keep the plan OFF: it is a cursor.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 8a. Company sales per day: running total on every order first
DROP TABLE IF EXISTS #Day1;
GO
SELECT DISTINCT CAST(OrderDate AS date) AS OrderDay,
       SUM(Amount) OVER (ORDER BY CAST(OrderDate AS date)) AS RunningTotal
INTO #Day1
FROM dbo.Orders;
GO

-- 8b. GROUP BY the day first
DROP TABLE IF EXISTS #Day2;
GO
WITH Daily AS
(
    SELECT CAST(OrderDate AS date) AS OrderDay, SUM(Amount) AS DayTotal
    FROM dbo.Orders
    GROUP BY CAST(OrderDate AS date)
)
SELECT OrderDay, SUM(DayTotal) OVER (ORDER BY OrderDay ROWS UNBOUNDED PRECEDING) AS RunningTotal
INTO #Day2
FROM Daily;
GO

-- 8c. The total of today: running total, then keep the last row
DROP TABLE IF EXISTS #Now1;
GO
WITH Totals AS
(
    SELECT CustomerID,
           SUM(Amount) OVER (PARTITION BY CustomerID
                             ORDER BY OrderDate, OrderID
                             ROWS UNBOUNDED PRECEDING) AS TotalNow,
           ROW_NUMBER() OVER (PARTITION BY CustomerID
                              ORDER BY OrderDate DESC, OrderID DESC) AS rn
    FROM dbo.Orders
)
SELECT CustomerID, TotalNow
INTO #Now1
FROM Totals
WHERE rn = 1;
GO

-- 8d. A plain GROUP BY
DROP TABLE IF EXISTS #Now2;
GO
SELECT CustomerID, SUM(Amount) AS TotalNow
INTO #Now2
FROM dbo.Orders
GROUP BY CustomerID;
GO
SET STATISTICS IO, TIME OFF;
GO

-- Same answers?
SELECT (SELECT COUNT(*) FROM #Day2) AS Days,
       (SELECT COUNT(*) FROM (SELECT * FROM #Day1 EXCEPT SELECT * FROM #Day2) AS a) AS DifferentDays,
       (SELECT COUNT(*) FROM #Now2) AS Customers,
       (SELECT COUNT(*) FROM (SELECT * FROM #Now1 EXCEPT SELECT * FROM #Now2) AS b) AS DifferentCustomers;
GO

-- 8e. A voucher at 500, then start again at zero. The 2,400 best customers.
SET NOCOUNT ON;
DROP TABLE IF EXISTS #Voucher;
CREATE TABLE #Voucher (CustomerID int NOT NULL, OrderID int NOT NULL, Amount decimal(10,2) NOT NULL,
                       Points decimal(38,2) NOT NULL, Voucher bit NOT NULL);
GO
SET NOCOUNT ON;
DECLARE @start datetime2 = SYSDATETIME();
DECLARE @CustomerID int, @OrderID int, @Amount decimal(10,2),
        @Previous int = 0, @Points decimal(38,2) = 0;

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT CustomerID, OrderID, Amount
    FROM dbo.Orders
    WHERE CustomerID <= 2400
    ORDER BY CustomerID, OrderDate, OrderID;

BEGIN TRAN;
OPEN c;
FETCH NEXT FROM c INTO @CustomerID, @OrderID, @Amount;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF @CustomerID <> @Previous SET @Points = 0;
    SET @Points += @Amount;
    INSERT #Voucher VALUES (@CustomerID, @OrderID, @Amount, @Points, CASE WHEN @Points >= 500 THEN 1 ELSE 0 END);
    IF @Points >= 500 SET @Points = 0;               -- the rule: start again after a voucher
    SET @Previous = @CustomerID;
    FETCH NEXT FROM c INTO @CustomerID, @OrderID, @Amount;
END
CLOSE c;
DEALLOCATE c;
COMMIT;

SELECT COUNT(*) AS Orders, SUM(CAST(Voucher AS int)) AS Vouchers,
       DATEDIFF(MILLISECOND, @start, SYSDATETIME()) AS ElapsedMs
FROM #Voucher;

SELECT TOP (10) v.CustomerID, v.OrderID, v.Amount, v.Points, v.Voucher
FROM #Voucher AS v
JOIN dbo.Orders AS o ON o.OrderID = v.OrderID
WHERE v.CustomerID = 1
ORDER BY o.OrderDate, o.OrderID;
GO
