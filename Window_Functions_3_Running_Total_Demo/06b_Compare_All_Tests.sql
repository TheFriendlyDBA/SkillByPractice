/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

ARE THE TESTS CORRECT? This file runs all four tests on the same 2,400 customers,
then compares every total with TEST 1, the cursor. Run the whole file in one window: the results
are in temp tables. Keep the actual plan OFF (TEST 1 is a cursor).
*****************************************************************************************/

USE SalesLab;
GO

-- TEST 1: cursor
SET NOCOUNT ON;
DROP TABLE IF EXISTS #Test1;
CREATE TABLE #Test1 (CustomerID int NOT NULL, OrderID int NOT NULL, RunningTotal decimal(38,2) NOT NULL);
GO
SET NOCOUNT ON;
DECLARE @start datetime2 = SYSDATETIME(),
        @cpu   int = (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID);
DECLARE @CustomerID int, @OrderID int, @Amount decimal(10,2),
        @Previous int = 0, @Total decimal(38,2) = 0;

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
    IF @CustomerID <> @Previous SET @Total = 0;      -- a new customer starts at zero
    SET @Total += @Amount;
    SET @Previous = @CustomerID;
    INSERT #Test1 VALUES (@CustomerID, @OrderID, @Total);
    FETCH NEXT FROM c INTO @CustomerID, @OrderID, @Amount;
END
CLOSE c;
DEALLOCATE c;
COMMIT;

SELECT COUNT(*) AS Orders,
       DATEDIFF(MILLISECOND, @start, SYSDATETIME()) AS ElapsedMs,
       (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID) - @cpu AS CpuMs
FROM #Test1;
GO

-- TEST 2: self-join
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

-- TEST 3: SUM OVER, default
DROP TABLE IF EXISTS #Test3;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate) AS RunningTotal
INTO #Test3
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO

-- TEST 4: SUM OVER with ROWS and a tiebreaker
DROP TABLE IF EXISTS #Test4;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate, OrderID
                         ROWS UNBOUNDED PRECEDING) AS RunningTotal
INTO #Test4
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO

-- COMPARE: the cursor adds one order at a time. How many totals are different from it?
SELECT COUNT(*) AS Orders,
       SUM(CASE WHEN t2.RunningTotal = t1.RunningTotal THEN 0 ELSE 1 END) AS SelfJoin_Wrong,
       SUM(CASE WHEN t3.RunningTotal = t1.RunningTotal THEN 0 ELSE 1 END) AS Default_Wrong,
       SUM(CASE WHEN t4.RunningTotal = t1.RunningTotal THEN 0 ELSE 1 END) AS Rows_Wrong
FROM #Test1 AS t1
LEFT JOIN #Test2 AS t2 ON t2.OrderID = t1.OrderID
LEFT JOIN #Test3 AS t3 ON t3.OrderID = t1.OrderID
LEFT JOIN #Test4 AS t4 ON t4.OrderID = t1.OrderID;
GO
