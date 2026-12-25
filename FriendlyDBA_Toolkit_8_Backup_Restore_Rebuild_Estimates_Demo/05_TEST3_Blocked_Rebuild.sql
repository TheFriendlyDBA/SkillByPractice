/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: A REBUILD THAT DOES NOT MOVE
Problem:   the rebuild has been running for minutes, but another session holds the table.
Symptoms:  0 percent again. It looks the same as a rebuild that works.
Solution:  sp_Estimates says BLOCKED and names the blocking session.
*****************************************************************************************/
USE ToolkitShop;
GO
ALTER INDEX PK_OrderHistory ON dbo.OrderHistory REBUILD WITH (MAXDOP = 1);
GO
