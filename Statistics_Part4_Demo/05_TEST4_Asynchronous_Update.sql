/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: the first query does not wait, but it works with the old numbers.
*****************************************************************************************/
USE SupportDemo;
GO
-- 4a. These statistics always read every row, so an update takes longer
UPDATE STATISTICS dbo.Orders IX_Orders_Status WITH FULLSCAN, PERSIST_SAMPLE_PERCENT = ON;
GO
UPDATE TOP (150000) dbo.Orders SET Status = 'On hold' WHERE Status = 'Shipped';
GO
SET STATISTICS TIME ON;
GO
-- 4b. Synchronous, the default: the first query waits
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE Status = 'On hold' OPTION (RECOMPILE);
GO
-- 4c. Turn asynchronous ON, and change 150,000 orders again
ALTER DATABASE SupportDemo SET AUTO_UPDATE_STATISTICS_ASYNC ON;
GO
UPDATE TOP (150000) dbo.Orders SET Status = 'Refunded' WHERE Status = 'Shipped';
GO
-- 4d. The first query does not wait. Compare estimated and actual rows
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE Status = 'Refunded' OPTION (RECOMPILE);
GO
-- 4e. A minute later, the same query again
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE Status = 'Refunded' OPTION (RECOMPILE);
GO
-- 4f. Back to the default
ALTER DATABASE SupportDemo SET AUTO_UPDATE_STATISTICS_ASYNC OFF;
GO
