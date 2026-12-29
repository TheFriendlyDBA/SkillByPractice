/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: the same query, but SQL Server does not know the value.

PROBLEM : the value is in a variable, so SQL Server cannot look it up in the histogram.
SYMPTOMS: 4 million rows estimated, 50 rows returned, and the whole table is read.
SOLUTION: let SQL Server see the value.
*****************************************************************************************/
USE StatisticsDemo;
GO
SET STATISTICS IO, TIME ON;
GO
-- 4a. The value is in the query
SELECT OrderID, CustomerID, OrderTotal
FROM dbo.Orders
WHERE Status = 'Pending';
GO
-- 4b. The value is in a variable
DECLARE @Status varchar(20) = 'Pending';

SELECT OrderID, CustomerID, OrderTotal
FROM dbo.Orders
WHERE Status = @Status;
GO
-- 4c. Where does the guess come from? 1 divided by 5 different values, times 20 million rows
DBCC SHOW_STATISTICS ('dbo.Orders', 'IX_Orders_Status') WITH DENSITY_VECTOR;
GO
-- 4d. RECOMPILE lets SQL Server see the value
DECLARE @Status varchar(20) = 'Pending';

SELECT OrderID, CustomerID, OrderTotal
FROM dbo.Orders
WHERE Status = @Status
OPTION (RECOMPILE);
GO
