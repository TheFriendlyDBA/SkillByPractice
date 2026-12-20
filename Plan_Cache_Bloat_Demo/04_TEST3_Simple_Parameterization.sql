/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: doesn't SQL Server fix this by itself?
Problem:  only for very simple queries. "Simple parameterization" turns the number into a
          parameter, but only when the plan is trivial (one table, one obvious plan).
          A join, a GROUP BY, or a choice between plans, and it gives up.
Symptoms: the simple lookup gets one shared Prepared plan (plus a small "shell" per text).
          The customer summary from TEST 1 got nothing: one full plan per number.
*****************************************************************************************/

USE PlanCacheDemo;
GO

ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO

-- 3a. A simple lookup, one table, by primary key, 1,000 different numbers
EXEC dbo.RunAppQueries
     @Query = N'SELECT CustomerName, City, CreditLimit
FROM dbo.Customers
WHERE CustomerID = @id;',
     @Calls = 1000,
     @Style = 'literal';
GO

EXEC dbo.ShowPlanCache;
GO
