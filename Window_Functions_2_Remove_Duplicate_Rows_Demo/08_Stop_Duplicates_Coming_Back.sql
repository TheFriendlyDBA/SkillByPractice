/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION, LAST STEP: a unique index, so the duplicates cannot come back.
Run it after the table is clean: on a table with duplicates, CREATE UNIQUE INDEX fails.
8a. Create the unique index on the column that makes a row the same.
8b. The import job runs again. The index stops it with an error, and no row is added.
8c. With IGNORE_DUP_KEY the job does not fail: new orders go in, known orders are skipped.
*****************************************************************************************/

USE SalesLab;
GO

-- 8a. One row per order, from now on
CREATE UNIQUE INDEX UX_OrderImport_OrderID ON dbo.OrderImport (OrderID);
GO

-- 8b. The import job sends 1,000 orders we already have, and 5 new ones
DROP TABLE IF EXISTS #NextFile;
SELECT 30000000 + OrderID AS ImportID, OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress,
       CAST('2026-01-06 02:00' AS datetime2(0)) AS LoadedAt
INTO #NextFile
FROM dbo.Orders
WHERE OrderID <= 1000 OR OrderID BETWEEN 10000001 AND 10000005;

INSERT dbo.OrderImport SELECT * FROM #NextFile;
GO

-- 8c. The same file again, but known orders are skipped
CREATE UNIQUE INDEX UX_OrderImport_OrderID ON dbo.OrderImport (OrderID)
WITH (IGNORE_DUP_KEY = ON, DROP_EXISTING = ON);
GO
INSERT dbo.OrderImport SELECT * FROM #NextFile;
SELECT @@ROWCOUNT AS RowsAdded;
GO
EXEC dbo.CheckImport;
GO
