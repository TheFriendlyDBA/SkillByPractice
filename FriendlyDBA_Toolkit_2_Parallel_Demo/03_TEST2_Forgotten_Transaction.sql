/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: A FORGOTTEN TRANSACTION (run this in its own query window, BEFORE the report)
Problem:  someone fixes a few orders inside a transaction and forgets to COMMIT.
          The report needs those rows. Only one of its threads reads them, so only that
          thread waits on the lock; the other threads finish their part and wait for it.
Requires: ToolkitShop (01) with the shop load running (Start-ShopLoad.ps1).
*****************************************************************************************/
USE ToolkitShop;
GO
BEGIN TRAN;
UPDATE dbo.Orders
SET Status = 2
WHERE OrderId BETWEEN 1 AND 50;
-- ...no COMMIT. The window stays open. ROLLBACK here is the fix.
