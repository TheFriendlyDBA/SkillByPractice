/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 1: send the number as a parameter (the real fix).
In T-SQL that is sp_executesql. In application code it is a parameterized command
(for example SqlCommand with a SqlParameter in .NET). The query text never changes,
so SQL Server compiles it once and reuses the plan for every customer.
Trade-off: it needs a code change in the app. And one plan now serves every customer,
so a customer with very different data can get a plan built for someone else
(parameter sniffing: see file 08).
*****************************************************************************************/

USE PlanCacheDemo;
GO

ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO

-- 6a. The same summary, with the customer number as a parameter
EXEC sys.sp_executesql
     N'SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = @id
GROUP BY c.CustomerName;',
     N'@id int',
     @id = 2;
GO
EXEC sys.sp_executesql
     N'SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = @id
GROUP BY c.CustomerName;',
     N'@id int',
     @id = 3;
GO

-- 6b. The busy morning again, 1,000 customers, parameterized
EXEC dbo.RunAppQueries
     @Query = N'SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = @id
GROUP BY c.CustomerName;',
     @Calls = 1000,
     @Style = 'sp_executesql';
GO

EXEC dbo.ShowPlanCache;
GO
