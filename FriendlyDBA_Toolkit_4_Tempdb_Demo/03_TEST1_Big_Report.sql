/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1b: A BIG REPORT THAT SPILLS TO TEMPDB (run this in its own query window)
Problem:  a report sorts 14 million rows with a small memory grant, so the sort spills
          to tempdb while it runs.
Requires: ToolkitShop (01).
*****************************************************************************************/
USE ToolkitShop;
GO
SELECT COUNT(*) AS report_rows
FROM (
    SELECT c.City, ol.ProductId, ol.Price, m.k, CONVERT(char(300), c.Name) AS Name,
           ROW_NUMBER() OVER (ORDER BY c.City, ol.Price DESC, CHECKSUM(NEWID())) AS rn
    FROM dbo.OrderLines ol
    JOIN dbo.Orders o ON o.OrderId = ol.OrderId
    JOIN dbo.Customers c ON c.CustomerId = o.CustomerId
    CROSS JOIN (SELECT TOP (30) 1 AS k FROM sys.all_objects) m   -- 30 copies of each line
) x
WHERE x.rn % 1000 = 0
OPTION (MAXDOP 1, MAX_GRANT_PERCENT = 1);
