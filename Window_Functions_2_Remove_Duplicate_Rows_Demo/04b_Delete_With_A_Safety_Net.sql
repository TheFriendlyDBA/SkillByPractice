/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

A SAFETY NET: two ways to protect yourself when you delete.
4a. BEGIN TRAN, delete, check, and ROLLBACK if the numbers are wrong. Here we use the wrong columns on purpose.
4b. OUTPUT keeps a copy of every deleted row in another table.
An open transaction holds its locks: check fast, then COMMIT or ROLLBACK. Do not go for coffee.
*****************************************************************************************/

USE SalesLab;
GO
EXEC dbo.ResetImport 5;
GO

-- 4a. The wrong columns: same customer, same time
BEGIN TRAN;

WITH Numbered AS
(
    SELECT ROW_NUMBER() OVER (PARTITION BY CustomerID, OrderDate
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
)
DELETE FROM Numbered
WHERE rn > 1;

SELECT @@ROWCOUNT AS RowsDeleted;
EXEC dbo.CheckImport;                -- RealOrders must still be 10,000,000
GO

-- The numbers are wrong: undo it
ROLLBACK;
EXEC dbo.CheckImport;
GO

-- 4b. The right column, and a copy of every deleted row
DROP TABLE IF EXISTS dbo.DeletedOrders;
CREATE TABLE dbo.DeletedOrders
(
    ImportID int, OrderID int, Amount decimal(10,2), LoadedAt datetime2(0),
    DeletedAt datetime2(0) DEFAULT SYSDATETIME()
);
GO
DECLARE @start datetime2 = SYSDATETIME();

WITH Numbered AS
(
    SELECT ImportID, OrderID, Amount, LoadedAt,
           ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
)
DELETE FROM Numbered
OUTPUT deleted.ImportID, deleted.OrderID, deleted.Amount, deleted.LoadedAt
INTO dbo.DeletedOrders (ImportID, OrderID, Amount, LoadedAt)
WHERE rn > 1;

SELECT CAST(DATEDIFF(MILLISECOND, @start, SYSDATETIME()) / 1000.0 AS decimal(9,1)) AS Seconds;
SELECT COUNT(*) AS SavedRows FROM dbo.DeletedOrders;
EXEC dbo.CheckImport;
GO
