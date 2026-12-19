/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: two filters that are related.
Problem:  every Halifax customer is in Nova Scotia, so Province = 'NS' removes nothing.
          SQL Server doesn't know that. It treats the two filters as unrelated.
Symptoms: each filter alone is estimated right. Together: estimated rows far below actual,
          a small memory grant, and a Sort that spills to tempdb (yellow warning).
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE EstimateDemo;
GO

-- 1a. One filter: City. Estimated 10,000, actual 10,000
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax'
ORDER BY SignupDate DESC;
GO

-- 1b. One filter: Province. Estimated 30,000, actual 30,000
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE Province = 'NS'
ORDER BY SignupDate DESC;
GO

-- 1c. Both filters. Same 10,000 rows come back. What does SQL Server expect?
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS'
ORDER BY SignupDate DESC;
GO
