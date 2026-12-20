/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: the app types the customer number into the query text.
Problem:  to SQL Server, "CustomerID = 2" and "CustomerID = 3" are two different queries.
          Each new text gets its own plan, compiled from scratch and kept in the plan cache.
Symptoms: thousands of Adhoc plans, each used once (single-use), all the same query,
          taking megabytes of memory that the buffer pool could use for data.
*****************************************************************************************/

USE PlanCacheDemo;
GO

-- Start with an empty plan cache for this database
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO

-- 1a. The app's customer summary, for customer 2 and for customer 3
SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = 2
GROUP BY c.CustomerName;
GO
SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = 3
GROUP BY c.CustomerName;
GO

-- Two queries, two plans?
EXEC dbo.ShowPlanCache;
GO

-- 1b. A busy morning: the app sends the same summary for 1,000 customers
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
