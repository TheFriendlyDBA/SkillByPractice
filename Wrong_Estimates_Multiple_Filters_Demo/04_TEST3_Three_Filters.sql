/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: add a third related filter and the guess gets worse.
Area code 902 covers Nova Scotia and PEI (4% of customers). Halifax is always 902.
Old CE:  1% x 3% x 4%                         ->  12 rows
New CE:  1% x sqrt(3%) x fourth root of 4%    ->  775 rows
Actual:  10,000.  Every extra related filter pushes the estimate further down.
*****************************************************************************************/

USE EstimateDemo;
GO

-- 3a. Old CE, three filters
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS' AND AreaCode = '902'
ORDER BY SignupDate DESC
OPTION (USE HINT('FORCE_LEGACY_CARDINALITY_ESTIMATION'));
GO

-- 3b. New CE, three filters
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS' AND AreaCode = '902'
ORDER BY SignupDate DESC;
GO
