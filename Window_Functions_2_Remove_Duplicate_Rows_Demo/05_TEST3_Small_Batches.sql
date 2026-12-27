/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: small batches. Find the duplicates one time, then delete 4,000 rows per transaction.
It takes longer in total. But other users wait for one short batch, not for the whole delete.
5a. Without a hint, SQL Server scans the table for every batch, and locks the whole table.
5b. With LOOP JOIN it goes straight to the 4,000 rows, and locks only those.
Leave the actual plan OFF here: it would collect a plan for every batch.
EXEC dbo.ResetImport makes the same rows again before every run. It is not part of the timing.
*****************************************************************************************/

USE SalesLab;
GO
EXEC dbo.ResetImport 5;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

-- 5a. No hint
DROP TABLE IF EXISTS #Duplicates;

DECLARE @start datetime2 = SYSDATETIME();
-- Find the duplicates one time, and number them
SELECT ImportID, ROW_NUMBER() OVER (ORDER BY ImportID) AS Seq
INTO #Duplicates
FROM
(
    SELECT ImportID,
           ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
) AS x
WHERE rn > 1;
CREATE UNIQUE CLUSTERED INDEX CX_Duplicates ON #Duplicates (Seq);

DECLARE @from int = 1, @size int = 4000, @rows int = 1, @batches int = 0,
        @t datetime2, @ms int, @longest int = 0, @tableLocks int = 0;
WHILE @rows > 0
BEGIN
    SET @t = SYSDATETIME();
    BEGIN TRAN;
    DELETE o
    FROM dbo.OrderImport AS o
    JOIN #Duplicates     AS d ON d.ImportID = o.ImportID
    WHERE d.Seq >= @from AND d.Seq < @from + @size;
    SET @rows = @@ROWCOUNT;
    -- only to measure: did this batch lock the whole table?
    IF EXISTS (SELECT 1 FROM sys.dm_tran_locks
               WHERE request_session_id = @@SPID AND resource_type = 'OBJECT' AND request_mode = 'X'
                 AND resource_associated_entity_id = OBJECT_ID('dbo.OrderImport')) SET @tableLocks += 1;
    COMMIT;
    SET @ms = DATEDIFF(MILLISECOND, @t, SYSDATETIME());
    IF @ms > @longest SET @longest = @ms;
    IF @rows > 0 SET @batches += 1;
    SET @from += @size;
END
SELECT @batches AS Batches, @tableLocks AS BatchesThatLockedTheTable, @longest AS LongestBatchMs,
       DATEDIFF(SECOND, @start, SYSDATETIME()) AS TotalSeconds;
GO
EXEC dbo.CheckImport;
GO

EXEC dbo.ResetImport 5;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

-- 5b. LOOP JOIN
DROP TABLE IF EXISTS #Duplicates;

DECLARE @start datetime2 = SYSDATETIME();
-- Find the duplicates one time, and number them
SELECT ImportID, ROW_NUMBER() OVER (ORDER BY ImportID) AS Seq
INTO #Duplicates
FROM
(
    SELECT ImportID,
           ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
) AS x
WHERE rn > 1;
CREATE UNIQUE CLUSTERED INDEX CX_Duplicates ON #Duplicates (Seq);

DECLARE @from int = 1, @size int = 4000, @rows int = 1, @batches int = 0,
        @t datetime2, @ms int, @longest int = 0, @tableLocks int = 0;
WHILE @rows > 0
BEGIN
    SET @t = SYSDATETIME();
    BEGIN TRAN;
    DELETE o
    FROM dbo.OrderImport AS o
    JOIN #Duplicates     AS d ON d.ImportID = o.ImportID
    WHERE d.Seq >= @from AND d.Seq < @from + @size
    OPTION (LOOP JOIN);
    SET @rows = @@ROWCOUNT;
    -- only to measure: did this batch lock the whole table?
    IF EXISTS (SELECT 1 FROM sys.dm_tran_locks
               WHERE request_session_id = @@SPID AND resource_type = 'OBJECT' AND request_mode = 'X'
                 AND resource_associated_entity_id = OBJECT_ID('dbo.OrderImport')) SET @tableLocks += 1;
    COMMIT;
    SET @ms = DATEDIFF(MILLISECOND, @t, SYSDATETIME());
    IF @ms > @longest SET @longest = @ms;
    IF @rows > 0 SET @batches += 1;
    SET @from += @size;
END
SELECT @batches AS Batches, @tableLocks AS BatchesThatLockedTheTable, @longest AS LongestBatchMs,
       DATEDIFF(SECOND, @start, SYSDATETIME()) AS TotalSeconds;
GO
EXEC dbo.CheckImport;
GO
