/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: join the view to a small list of customers.
Problem:  we want the order history of the 20 VIP customers. The filter is on the
          Customers table, and reaches the view only through the join. A join is not a
          filter SQL Server pushes below a window function, so it computes the window
          for all 2,000 customers first, then keeps the 20 it needs.
Symptoms: full scan of all 200,000 orders, a big Sort, the window operators, then the join.
          1% of the rows come back for the price of all of them.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE WindowViewDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 3a. Order history of the VIP customers, through the view
SELECT c.CustomerName, h.OrderID, h.StoreID, h.OrderDate, h.Amount,
       h.OrderNo_NewestFirst, h.CustomerTotal
FROM dbo.Customers AS c
JOIN dbo.CustomerOrderHistory AS h ON h.CustomerID = c.CustomerID
WHERE c.Tier = 'VIP';
GO

SET STATISTICS IO, TIME OFF;
GO
