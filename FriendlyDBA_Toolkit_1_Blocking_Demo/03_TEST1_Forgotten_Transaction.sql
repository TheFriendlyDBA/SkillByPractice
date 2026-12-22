/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: THE FORGOTTEN TRANSACTION (run this in its own query window)
Problem:  someone changes prices in SSMS, inside a transaction, and goes to lunch.
          The UPDATE finished, but the transaction is still open, so its locks stay.
Requires: ToolkitShop (01) with the shop load running (Start-ShopLoad.ps1).
*****************************************************************************************/
USE ToolkitShop;
GO
BEGIN TRAN;
UPDATE dbo.Products
SET Price = Price * 1.05
WHERE ProductId <= 100;
-- ...no COMMIT. The window stays open.
