/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: A PRICE UPDATE, NOT COMMITTED (run this in its own query window)
Problem:  someone raises the price of 20 products inside a transaction and forgets to
          COMMIT. The shop's product pages and orders for those products wait.
Requires: ToolkitShop (01) with the shop load running (Start-ShopLoad.ps1).
*****************************************************************************************/
USE ToolkitShop;
GO
BEGIN TRAN;
UPDATE dbo.Products
SET Price = Price * 1.05
WHERE ProductId <= 20;
-- ...no COMMIT. The window stays open. ROLLBACK here is the fix.
