/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: A NORMAL INDEX REBUILD
Problem:   the rebuild is running, and SQL Server says 0 percent until the end.
Symptoms:  percent_complete = 0 and estimated_completion_time = 0 in sys.dm_exec_requests.
Solution:  sp_Estimates counts the rows already done and measures the speed.
*****************************************************************************************/
USE ToolkitShop;
GO
ALTER INDEX PK_OrderHistory ON dbo.OrderHistory REBUILD WITH (ONLINE = ON, MAXDOP = 1);
GO
