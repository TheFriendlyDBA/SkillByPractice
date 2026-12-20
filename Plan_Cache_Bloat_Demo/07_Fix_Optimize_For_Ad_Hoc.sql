/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 2: 'optimize for ad hoc workloads' (when you can't change the app).
The first time a query text runs, SQL Server keeps only a small "plan stub".
The full plan is kept only if the same text runs a second time.
Trade-off: it saves memory, not CPU. Every new text is still compiled. A query that
really runs twice is compiled twice. It is a server-wide setting (every database).
This demo turns it on, then puts it back as it was (off) at the end.
SQL Server 2019 and later also have a database-level switch that touches only one database:
  ALTER DATABASE SCOPED CONFIGURATION SET OPTIMIZE_FOR_AD_HOC_WORKLOADS = ON;
*****************************************************************************************/

USE PlanCacheDemo;
GO

-- 7a. Turn it on (server-wide)
EXEC sys.sp_configure 'show advanced options', 1;
RECONFIGURE;
EXEC sys.sp_configure 'optimize for ad hoc workloads', 1;
RECONFIGURE;
GO

-- 7b. The app sends its 1,000 customer summaries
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

-- 7c. The same 1,000 texts a second time: now the full plans are kept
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

-- 7d. Lab server: put it back as it was
EXEC sys.sp_configure 'optimize for ad hoc workloads', 0;
RECONFIGURE;
EXEC sys.sp_configure 'show advanced options', 0;
RECONFIGURE;
GO
