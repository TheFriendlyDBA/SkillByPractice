/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

         Makes statistics out of date so you can see them with sp_Stats.
         Creates the small database FDBA_StatsTest (under 100 MB) and drops it at the end.
*****************************************************************************************/

------------------------------------------------------------------------------------------
-- SETUP
------------------------------------------------------------------------------------------
USE master;
GO
CREATE DATABASE FDBA_StatsTest;
GO
ALTER DATABASE FDBA_StatsTest SET RECOVERY SIMPLE;
GO
USE FDBA_StatsTest;
GO
CREATE TABLE dbo.Orders
(
     OrderID    INT         NOT NULL
    ,CustomerID INT         NOT NULL
    ,Status     VARCHAR(20) NOT NULL
    ,Amount     INT         NOT NULL
);
INSERT INTO dbo.Orders
SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT 1)), ABS(CHECKSUM(NEWID())) % 10000, 'Complete', 10
FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b;

CREATE UNIQUE CLUSTERED INDEX PK_Orders ON dbo.Orders (OrderID);
CREATE INDEX IX_CustomerID ON dbo.Orders (CustomerID);
CREATE STATISTICS ST_Amount ON dbo.Orders (Amount) WITH FULLSCAN, NORECOMPUTE;
GO
-- Status has no index. This query makes SQL Server create a _WA_Sys statistic for it.
-- RECOMPILE is needed: with a saved plan from an earlier run, SQL Server creates nothing.
SELECT COUNT(*) FROM dbo.Orders WHERE Status = 'New' AND CustomerID > 0 OPTION (RECOMPILE);
GO

------------------------------------------------------------------------------------------
-- TEST 1: everything is fresh. The first call returns no rows, the second returns
--         4 statistics: 2 INDEX, 1 SYSTEM, 1 CUSTOM.
------------------------------------------------------------------------------------------
EXEC sp_Stats;
EXEC sp_Stats @onlyModified = 0;
GO

------------------------------------------------------------------------------------------
-- TEST 2: change 10,000 rows. The limit for 200,000 rows is 14,142 changes.
--         Status shows BELOW LIMIT, about 71 % of the limit.
------------------------------------------------------------------------------------------
UPDATE TOP (10000) dbo.Orders SET Status = 'New' WHERE Status = 'Complete';
EXEC sp_Stats;
GO

------------------------------------------------------------------------------------------
-- TEST 3: change 10,000 more. Now the _WA_Sys statistic is LIMIT REACHED.
------------------------------------------------------------------------------------------
UPDATE TOP (10000) dbo.Orders SET Status = 'New' WHERE Status = 'Complete';
EXEC sp_Stats @type = 'SYSTEM';
GO

------------------------------------------------------------------------------------------
-- TEST 4: an index rebuild does not update the _WA_Sys statistic. It is still in the list.
------------------------------------------------------------------------------------------
ALTER INDEX ALL ON dbo.Orders REBUILD;
EXEC sp_Stats;
GO

------------------------------------------------------------------------------------------
-- TEST 5: NORECOMPUTE. SQL Server will never update ST_Amount by itself: AUTO-UPDATE OFF.
------------------------------------------------------------------------------------------
UPDATE TOP (20000) dbo.Orders SET Amount = 20;
EXEC sp_Stats @type = 'CUSTOM';
GO

------------------------------------------------------------------------------------------
-- TEST 6: sp_updatestats updates every statistic that has changes, _WA_Sys included.
--         After it, sp_Stats returns no rows.
------------------------------------------------------------------------------------------
EXEC sp_updatestats;
EXEC sp_Stats;
GO

------------------------------------------------------------------------------------------
-- CLEANUP
------------------------------------------------------------------------------------------
USE master;
GO
ALTER DATABASE FDBA_StatsTest SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE FDBA_StatsTest;
GO
