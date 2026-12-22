/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: AN EXPORT, NO LIMIT (run this in its own query window)
Problem:  an export copies every order line into a #temp table. Nothing stops one
          session from taking as much of tempdb as it wants.
Requires: ToolkitShop (01) with the shop load running (Start-ShopLoad.ps1).
*****************************************************************************************/
USE ToolkitShop;
GO
SELECT ol.OrderId, ol.LineNumber, ol.ProductId, ol.Qty, ol.Price,
       o.CustomerId, o.OrderDate, CONVERT(char(400), 'export') AS ExportNote
INTO #Export
FROM dbo.OrderLines ol
JOIN dbo.Orders o ON o.OrderId = ol.OrderId;
-- ...close this window when done: the #temp table goes with it.
