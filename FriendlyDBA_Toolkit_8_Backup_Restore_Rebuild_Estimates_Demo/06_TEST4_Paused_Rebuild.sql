/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: A REBUILD THAT SOMEBODY PAUSED
Problem:   a resumable rebuild was paused, and nobody resumed it.
Symptoms:  no session, no wait, nothing in sys.dm_exec_requests.
Solution:  sp_Estimates lists it as PAUSED, with the command to resume it in next_step.
*****************************************************************************************/
USE ToolkitShop;
GO
ALTER INDEX PK_OrderHistory ON dbo.OrderHistory REBUILD
WITH (ONLINE = ON, RESUMABLE = ON, MAXDOP = 1);
GO
