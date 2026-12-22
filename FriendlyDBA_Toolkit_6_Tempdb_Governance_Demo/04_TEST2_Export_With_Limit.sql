/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: THE SAME EXPORT, WITH THE LIMIT (run this in its own query window)
Problem:  the export needs about 200 MB of tempdb; the default group may use 100 MB.
Expect:   error 1138 for this session only. The shop load keeps running.
Requires: 03 run first.
*****************************************************************************************/
USE ToolkitShop;
GO
SELECT ol.OrderId, ol.LineNumber, ol.ProductId, ol.Qty, ol.Price,
       o.CustomerId, o.OrderDate, CONVERT(char(400), 'export') AS ExportNote
INTO #Export
FROM dbo.OrderLines ol
JOIN dbo.Orders o ON o.OrderId = ol.OrderId;
