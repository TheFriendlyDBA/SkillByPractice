/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: which nightly job updates the statistics?

PROBLEM : the job is green, and the statistics are old.
SYMPTOMS: modification_counter is not zero after the job.
SOLUTION: TEST 2
*****************************************************************************************/
USE SupportDemo;
GO
-- 1a. One statistics object of each kind: an index, and _WA_Sys
CREATE INDEX IX_Orders_Status ON dbo.Orders (Status);
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE OrderTotal > 400 OPTION (RECOMPILE);
GO
-- 1b. A normal working day changes 100,000 orders in both columns
UPDATE TOP (100000) dbo.Orders SET Status = 'Pending' WHERE Status = 'Processing';
UPDATE TOP (100000) dbo.Orders SET OrderTotal = OrderTotal * 0.9 WHERE Status = 'Shipped';
GO
SELECT s.name, p.last_updated, p.rows_sampled, p.modification_counter, s.no_recompute
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 1c. Night 1: REORGANIZE
ALTER INDEX ALL ON dbo.Orders REORGANIZE;
GO
SELECT s.name, p.last_updated, p.rows_sampled, p.modification_counter, s.no_recompute
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 1d. Night 2: REBUILD
ALTER INDEX ALL ON dbo.Orders REBUILD;
GO
SELECT s.name, p.last_updated, p.rows_sampled, p.modification_counter, s.no_recompute
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
