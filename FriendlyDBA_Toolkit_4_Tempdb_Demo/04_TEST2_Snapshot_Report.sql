/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2a: A SNAPSHOT REPORT LEFT OPEN (run this in its own query window)
Problem:  a report reads the shop under SNAPSHOT isolation and its transaction is never
          committed. Row versions made since it started cannot be cleaned up.
Requires: ToolkitShop (01) with ALLOW_SNAPSHOT_ISOLATION ON (01 turns it on).
*****************************************************************************************/
USE ToolkitShop;
GO
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
BEGIN TRAN;
SELECT COUNT(*) AS orders FROM dbo.Orders;
-- ...no COMMIT. COMMIT here is the fix.
