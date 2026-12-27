/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: a numbers table. Take every number that should exist, and remove the ones we have.
Returns one row for each missing number.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test1;
GO
DECLARE @First int = (SELECT MIN(InvoiceNo) FROM dbo.Invoices),
        @Last  int = (SELECT MAX(InvoiceNo) FROM dbo.Invoices);

SELECT n AS MissingNo
INTO #Test1
FROM dbo.Numbers
WHERE n BETWEEN @First AND @Last
  AND NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = n)
OPTION (RECOMPILE);   -- lets SQL Server see the values in @First and @Last
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT COUNT(*) AS MissingNumbers FROM #Test1;
SELECT TOP (10) * FROM #Test1 ORDER BY MissingNo;
GO
