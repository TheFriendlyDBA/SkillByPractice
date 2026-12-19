/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the old and the new cardinality estimator (CE) guess differently.
Old CE (SQL Server 7.0 to 2012, CE version 70): filters are independent, multiply them.
        1% x 3% = 0.03%  ->  300 rows
New CE (2014+, compat level 120 and up): "exponential backoff", it assumes some overlap.
        most selective x square root of the next = 1% x sqrt(3%) = 0.17%  ->  1,732 rows
Actual: 10,000. Both are wrong; the new one is less wrong.
Which CE ran? The plan XML says CardinalityEstimationModelVersion (70 = old CE).
The hint below switches one query to the old CE. A whole database can switch too:
    ALTER DATABASE SCOPED CONFIGURATION SET LEGACY_CARDINALITY_ESTIMATION = ON;
*****************************************************************************************/

USE EstimateDemo;
GO

-- 2a. Old CE: multiplies the two filters
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS'
ORDER BY SignupDate DESC
OPTION (USE HINT('FORCE_LEGACY_CARDINALITY_ESTIMATION'));
GO

-- 2b. New CE (the default here): backs off, still too low
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS'
ORDER BY SignupDate DESC;
GO
