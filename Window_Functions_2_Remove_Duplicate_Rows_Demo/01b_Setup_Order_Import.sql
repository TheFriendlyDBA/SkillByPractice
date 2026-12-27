/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: an import table with duplicates, and a procedure to start each test with the same rows.
Run file 01 first: it creates the SalesLab database. Works on SQL Server 2017 and later.
  dbo.Import5     10,000,000 orders, and 500,000 of them were loaded again (5 percent)
  dbo.Import100   the import job ran twice: every one of the 10,000,000 orders is there two times
  dbo.OrderImport the table we clean. EXEC dbo.ResetImport 5 (or 100) fills it again.
A duplicate has the same OrderID, but a new ImportID and a new LoadedAt.
Needs about 13 GB more disk: the log file gets 10 GB, so it does not grow during a test.
*****************************************************************************************/

USE SalesLab;
GO
IF (SELECT SUM(size) / 128 FROM sys.database_files WHERE type = 1) < 10240
    ALTER DATABASE SalesLab MODIFY FILE (NAME = SalesLab_log, SIZE = 10240MB);
IF (SELECT SUM(size) / 128 FROM sys.database_files WHERE type = 0) < 14336
    ALTER DATABASE SalesLab MODIFY FILE (NAME = SalesLab, SIZE = 14336MB);
GO

DROP TABLE IF EXISTS dbo.OrderImport, dbo.OrderImport_New, dbo.OrderImport_Old, dbo.Import5, dbo.Import100;
GO

SELECT ISNULL(ImportID, 0) AS ImportID,      -- ISNULL: the new column does not allow NULL, so it can be the primary key
       OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress, LoadedAt
INTO dbo.Import5
FROM
(
    SELECT OrderID AS ImportID, OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress,
           CAST('2026-01-05 02:00' AS datetime2(0)) AS LoadedAt
    FROM dbo.Orders WHERE OrderID <= 10000000
    UNION ALL
    SELECT 10000000 + OrderID / 20, OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress, '2026-01-05 03:00'
    FROM dbo.Orders WHERE OrderID <= 10000000 AND OrderID % 20 = 0
) AS x;
GO

SELECT ISNULL(ImportID, 0) AS ImportID,      -- ISNULL: the new column does not allow NULL, so it can be the primary key
       OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress, LoadedAt
INTO dbo.Import100
FROM
(
    SELECT OrderID AS ImportID, OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress,
           CAST('2026-01-05 02:00' AS datetime2(0)) AS LoadedAt
    FROM dbo.Orders WHERE OrderID <= 10000000
    UNION ALL
    SELECT 10000000 + OrderID, OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress, '2026-01-05 03:00'
    FROM dbo.Orders WHERE OrderID <= 10000000
) AS x;
GO

CREATE OR ALTER PROCEDURE dbo.ResetImport @DuplicatePercent int
AS
BEGIN
    SET NOCOUNT ON;
    DROP TABLE IF EXISTS dbo.OrderImport, dbo.OrderImport_New, dbo.OrderImport_Old;
    IF @DuplicatePercent = 5 SELECT * INTO dbo.OrderImport FROM dbo.Import5;
    ELSE                     SELECT * INTO dbo.OrderImport FROM dbo.Import100;
    ALTER TABLE dbo.OrderImport ADD CONSTRAINT PK_OrderImport PRIMARY KEY CLUSTERED (ImportID);
    CHECKPOINT;
END
GO

-- Helper: what did the open transaction cost?
CREATE OR ALTER PROCEDURE dbo.ShowCost @start datetime2, @cpu int
AS
SELECT CAST(DATEDIFF(MILLISECOND, @start, SYSDATETIME()) / 1000.0 AS decimal(9,1))       AS Seconds,
       CAST((SELECT cpu_time - @cpu FROM sys.dm_exec_requests
             WHERE session_id = @@SPID) / 1000.0 AS decimal(9,1))                        AS CpuSeconds,
       CAST(d.database_transaction_log_bytes_used / 1048576.0 AS decimal(9,1))           AS LogMB
FROM sys.dm_tran_database_transactions AS d
JOIN sys.dm_tran_session_transactions  AS s ON s.transaction_id = d.transaction_id
WHERE s.session_id = @@SPID AND d.database_id = DB_ID();
GO

-- Helper: is the table correct after the delete?
CREATE OR ALTER PROCEDURE dbo.CheckImport
AS
SELECT COUNT(*)                            AS AllRows,
       COUNT(DISTINCT OrderID)             AS RealOrders,
       COUNT(*) - COUNT(DISTINCT OrderID)  AS Duplicates
FROM dbo.OrderImport;
GO

EXEC dbo.ResetImport 5;

SELECT COUNT(*)                            AS AllRows,
       COUNT(DISTINCT OrderID)             AS RealOrders,
       COUNT(*) - COUNT(DISTINCT OrderID)  AS Duplicates
FROM dbo.OrderImport;
GO
