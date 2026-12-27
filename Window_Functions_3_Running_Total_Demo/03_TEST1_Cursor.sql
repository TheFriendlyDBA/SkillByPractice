/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: a cursor. Read one order, add it to the total, save it, read the next one.
Correct, and easy to read. But SQL Server runs a small loop for every single order.
Only the 2,400 best customers here: about 1 million orders, not 20 million.
Keep the actual plan OFF for this file. SSMS would collect a plan for every order.
The loop would also print a time for every order, so we measure the time ourselves.
*****************************************************************************************/

USE SalesLab;
GO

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
