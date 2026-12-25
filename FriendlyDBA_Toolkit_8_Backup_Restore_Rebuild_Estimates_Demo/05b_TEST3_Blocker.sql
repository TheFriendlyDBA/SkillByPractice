/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3, the blocker: somebody changed one row and forgot to commit.
*****************************************************************************************/
USE ToolkitShop;
GO
BEGIN TRAN;
UPDATE dbo.OrderHistory SET Details = 'Corrected by support' WHERE HistoryId = 1;
GO
-- the fix: finish the transaction
ROLLBACK;
GO
