/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: the query is slow, but the query is not the problem.
Run 05b_Watch_The_Session.sql in a second window while step 4c is running.
*****************************************************************************************/
USE SupportDemo;
GO
-- 4a. Good intentions: these statistics must always read every row
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE OrderTotal > 499.50 OPTION (RECOMPILE);
GO
UPDATE STATISTICS dbo.Orders WITH FULLSCAN, COLUMNS, PERSIST_SAMPLE_PERCENT = ON;
GO
-- 4b. A discount changes 150,000 orders. That is over the limit
UPDATE TOP (150000) dbo.Orders SET OrderTotal = OrderTotal * 0.9 WHERE Status = 'Shipped';
GO
SET STATISTICS TIME ON;
GO
-- 4c. The first query
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE OrderTotal > 499.50;
GO
-- 4d. The same query again
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE OrderTotal > 499.50;
GO
