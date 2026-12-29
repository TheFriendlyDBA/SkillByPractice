/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 5: new rows arrive. The index has them at once, its statistics do not.
*****************************************************************************************/
USE StatisticsDemo;
GO
CREATE INDEX IX_OrderLines_Quantity ON dbo.OrderLines (Quantity);
GO
-- 5a. 200 new order lines, all with quantity 25
INSERT dbo.OrderLines (Quantity)
SELECT 25 FROM master.dbo.spt_values WHERE type = 'P' AND number BETWEEN 1 AND 200;
GO
-- 5b. The index finds all of them. Compare estimated and actual rows
SELECT LineID, Quantity FROM dbo.OrderLines WHERE Quantity = 25 OPTION (RECOMPILE);
GO
-- 5c. The statistics still describe the old table
SELECT s.name, p.last_updated, p.rows, p.modification_counter
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.OrderLines');
GO
-- 5d. Update the statistics, and run 5b again
UPDATE STATISTICS dbo.OrderLines WITH FULLSCAN;
GO
SELECT LineID, Quantity FROM dbo.OrderLines WHERE Quantity = 25 OPTION (RECOMPILE);
GO
