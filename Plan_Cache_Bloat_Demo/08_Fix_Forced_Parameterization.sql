/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 3: PARAMETERIZATION FORCED (database setting, no app change).
SQL Server turns the numbers in every query into parameters, even in joins and GROUP BYs.
The 1,000 texts share one plan.
Trade-off: now every query in the database can sniff. The first customer's plan is
reused for everyone, including a customer with 200,000 orders.
Turn on "Include Actual Execution Plan" (Ctrl+M) before 8b.
*****************************************************************************************/

USE PlanCacheDemo;
GO

-- 8a. Turn it on for this database, and send the 1,000 literal queries again
ALTER DATABASE PlanCacheDemo SET PARAMETERIZATION FORCED;
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
EXEC dbo.RunAppQueries
     @Query = N'SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = @id
GROUP BY c.CustomerName;',
     @Calls = 1000,
     @Style = 'literal';
GO
EXEC dbo.ShowPlanCache;
GO

-- 8b. The risk: a small customer runs first, then the big wholesale account
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
SET STATISTICS IO, TIME ON;
GO
SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = 42
GROUP BY c.CustomerName;
GO
SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = 1
GROUP BY c.CustomerName;
GO

-- 8c. The big customer with a plan of its own
SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = 1
GROUP BY c.CustomerName
OPTION (RECOMPILE);
GO
SET STATISTICS IO, TIME OFF;
GO

-- 8d. Put the database back to the default
ALTER DATABASE PlanCacheDemo SET PARAMETERIZATION SIMPLE;
GO
