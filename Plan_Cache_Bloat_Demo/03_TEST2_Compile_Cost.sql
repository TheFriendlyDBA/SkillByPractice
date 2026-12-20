/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: what does all that compiling cost?
Problem:  every new query text has to be compiled before it runs. Compiling burns CPU.
Symptoms: compilations close to the number of calls, and more CPU and time for the same work.
2a. The same text 1,000 times (customer 42 every time): one compile, then reuse.
2b. A new number every time (customers 2 to 1,001): a compile for every call.
Both runs do the same amount of reading. The difference is compiling.
*****************************************************************************************/

USE PlanCacheDemo;
GO

-- 2a. Same text every time
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
EXEC dbo.RunAppQueries
     @Query = N'SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = @id
GROUP BY c.CustomerName;',
     @Calls = 1000,
     @Style = 'same';
GO

-- 2b. A new number in the text every time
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
