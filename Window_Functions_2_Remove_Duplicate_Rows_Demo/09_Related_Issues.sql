/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. The ORDER BY decides which copy stays. If the second copy has a correction, keep the newest.
9b. Copy and swap loses indexes, permissions and defaults. The new table starts empty of all of them.
All on small tables, so you can run it anywhere.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. Order 502 was loaded again with a corrected amount: 90 became 60
DROP TABLE IF EXISTS #Import;
CREATE TABLE #Import (ImportID int PRIMARY KEY, OrderID int, Amount decimal(10,2), LoadedAt datetime2(0));
INSERT #Import VALUES (1, 501, 25, '2026-01-05 02:00'), (2, 502, 90, '2026-01-05 02:00'),
                      (3, 502, 60, '2026-01-05 03:00');

SELECT OrderID, Amount, LoadedAt,
       ROW_NUMBER() OVER (PARTITION BY OrderID ORDER BY ImportID)      AS KeepsOldest,
       ROW_NUMBER() OVER (PARTITION BY OrderID ORDER BY ImportID DESC) AS KeepsNewest
FROM #Import
ORDER BY OrderID, ImportID;
GO

-- 9b. A table with an index, a default and a permission
DROP TABLE IF EXISTS dbo.SwapDemo, dbo.SwapDemo_New, dbo.SwapDemo_Old;
CREATE TABLE dbo.SwapDemo
(
    ImportID int NOT NULL CONSTRAINT PK_SwapDemo PRIMARY KEY,
    OrderID  int NOT NULL,
    Status   varchar(10) NOT NULL CONSTRAINT DF_SwapDemo_Status DEFAULT 'New'
);
CREATE INDEX IX_SwapDemo_OrderID ON dbo.SwapDemo (OrderID);
GRANT SELECT ON dbo.SwapDemo TO public;
INSERT dbo.SwapDemo (ImportID, OrderID) VALUES (1, 501), (2, 502), (3, 502);

SELECT ImportID, OrderID, Status INTO dbo.SwapDemo_New FROM dbo.SwapDemo WHERE ImportID <> 2;   -- the copy

SELECT t.name AS TableName,
       (SELECT COUNT(*) FROM sys.indexes              WHERE object_id = t.object_id AND index_id > 0) AS Indexes,
       (SELECT COUNT(*) FROM sys.default_constraints  WHERE parent_object_id = t.object_id)           AS Defaults,
       (SELECT COUNT(*) FROM sys.database_permissions WHERE class = 1 AND major_id = t.object_id)     AS Permissions
FROM sys.tables AS t
WHERE t.name IN ('SwapDemo', 'SwapDemo_New')
ORDER BY t.name;
GO
DROP TABLE dbo.SwapDemo, dbo.SwapDemo_New;
GO

-- PRACTICE: some orders were loaded three or more times. Write a query that shows, for each of them,
-- the OrderID, how many copies there are, and the ImportID you would keep. Check it before you delete.
