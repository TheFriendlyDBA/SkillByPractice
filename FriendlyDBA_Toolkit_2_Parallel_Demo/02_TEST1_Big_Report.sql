/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: THE BIG REPORT (run this in its own query window)
Problem:  marketing runs a "products bought together, city by city, three weeks at a time"
          report from SSMS. It runs in parallel (several threads) and normally takes about
          a minute and a half. Today it does not finish.
Requires: ToolkitShop (01) with the shop load running (Start-ShopLoad.ps1).
*****************************************************************************************/
USE ToolkitShop;
GO
SELECT TOP (50) c.City, a.ProductId AS product_1, b.ProductId AS product_2,
       COUNT_BIG(*) AS times_bought_together
FROM dbo.OrderLines AS a
JOIN dbo.Orders     AS oa ON oa.OrderId = a.OrderId
JOIN dbo.Customers  AS c  ON c.CustomerId = oa.CustomerId
JOIN dbo.Orders     AS ob ON DATEDIFF(DAY, '2025-01-01', ob.OrderDate) / 21
                          = DATEDIFF(DAY, '2025-01-01', oa.OrderDate) / 21
JOIN dbo.Customers  AS cb ON cb.CustomerId = ob.CustomerId AND cb.City = c.City
JOIN dbo.OrderLines AS b  ON b.OrderId = ob.OrderId AND b.ProductId > a.ProductId
GROUP BY c.City, a.ProductId, b.ProductId
ORDER BY times_bought_together DESC;
GO
