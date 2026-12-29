/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: both statistics are fresh, and the two filters together are still wrong.
*****************************************************************************************/
USE SupportDemo;
GO
-- 4a. Each filter alone: compare estimated and actual rows
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE OrderDate = '2026-12-25' OPTION (RECOMPILE);
GO
-- 4b. Both filters together
SELECT COUNT(*) AS Orders FROM dbo.Orders
WHERE OrderDate = '2026-12-25' AND Status = 'Processing' OPTION (RECOMPILE);
GO
-- 4c. Statistics on both columns: does it help?
CREATE STATISTICS ST_OrderDate_Status ON dbo.Orders (OrderDate, Status) WITH FULLSCAN;
GO
SELECT COUNT(*) AS Orders FROM dbo.Orders
WHERE OrderDate = '2026-12-25' AND Status = 'Processing' OPTION (RECOMPILE);
GO
-- 4d. Filtered statistics: a histogram only for Processing
DROP STATISTICS dbo.Orders.ST_OrderDate_Status;
CREATE STATISTICS ST_OrderDate_Processing ON dbo.Orders (OrderDate)
WHERE Status = 'Processing' WITH FULLSCAN;
GO
SELECT COUNT(*) AS Orders FROM dbo.Orders
WHERE OrderDate = '2026-12-25' AND Status = 'Processing' OPTION (RECOMPILE);
GO
