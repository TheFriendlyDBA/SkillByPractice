/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 1: change the query.
6a. Drop the filter that adds nothing. City already decides Province.
    Trade-off: only safe when you know the data really works that way.
6b. Keep both filters, and tell the optimizer to assume they overlap
    (it uses the most selective filter: 1% -> 10,000 rows).
    Trade-off: applies to every filter in the query, needs SQL Server 2016 SP1 or later.
*****************************************************************************************/

USE EstimateDemo;
GO

-- 6a. One filter: the estimate is right again
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax'
ORDER BY SignupDate DESC;
GO

-- 6b. Both filters, with the hint
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS'
ORDER BY SignupDate DESC
OPTION (USE HINT('ASSUME_MIN_SELECTIVITY_FOR_FILTER_ESTIMATES'));
GO
