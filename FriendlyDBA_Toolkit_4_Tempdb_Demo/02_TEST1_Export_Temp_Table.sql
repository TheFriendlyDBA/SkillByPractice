/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1a: AN EXPORT INTO A #TEMP TABLE (run this in its own query window)
Problem:  an export job copies every order line into a #temp table and the session stays
          open, so the table stays in tempdb.
Requires: ToolkitShop (01) with the shop load running (Start-ShopLoad.ps1).
*****************************************************************************************/
USE ToolkitShop;
GO
SELECT ol.OrderId, ol.LineNumber, ol.ProductId, ol.Qty, ol.Price,
       o.CustomerId, o.OrderDate, CONVERT(char(400), 'export') AS ExportNote
INTO #Export
FROM dbo.OrderLines ol
JOIN dbo.Orders o ON o.OrderId = ol.OrderId;
-- ...the window stays open. DROP TABLE #Export (or closing the window) is the fix.
