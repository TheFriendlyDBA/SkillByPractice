/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM : the app calls CustomerReport and gets "Execution Timeout Expired".
SYMPTOMS: small customers are fast, customer 1 always fails after 30 seconds.
SOLUTION: prove it, find the query, fix the query.
First run the app:  .\OrderApp.ps1 -Server YourLabServer -Test 1
*****************************************************************************************/
USE TimeoutDemo;
GO
-- 1a. What the app saw
SELECT AppCall, Waited_ms, ErrorNumber, ErrorText FROM dbo.AppLog WHERE Test = 'TEST 1';

-- 1b. What SQL Server saw: the client cancelled the call
EXEC dbo.ShowTimeouts;

-- 1c. What Query Store kept
EXEC dbo.ShowQueryStore;
GO
-- 1d. How long does the report really need? SSMS has no timeout
SET STATISTICS TIME ON;
EXEC dbo.CustomerReport @CustomerID = 1;
SET STATISTICS TIME OFF;
GO
-- 1e. The fix: RANK reads the orders once
CREATE OR ALTER PROCEDURE dbo.CustomerReport_Fast @CustomerID int AS
SELECT TOP (10) OrderID, Amount, RANK() OVER (ORDER BY Amount DESC) AS AmountRank
FROM dbo.Orders
WHERE CustomerID = @CustomerID
ORDER BY AmountRank, OrderID;
GO
SET STATISTICS TIME ON;
EXEC dbo.CustomerReport_Fast @CustomerID = 1;
SET STATISTICS TIME OFF;
GO
