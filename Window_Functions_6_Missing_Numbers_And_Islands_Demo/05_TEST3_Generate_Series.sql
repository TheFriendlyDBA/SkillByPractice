/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: GENERATE_SERIES makes the numbers while the query runs. No numbers table to keep.
Needs SQL Server 2022 or later and compatibility level 160 or higher.
Returns one row for each missing number, like TEST 1.
The first and the last number are written in the query. With variables it can be far slower: see file 08.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test3;
GO
SELECT s.value AS MissingNo
INTO #Test3
FROM GENERATE_SERIES(1, 19999900) AS s
WHERE NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = s.value);
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT COUNT(*) AS MissingNumbers FROM #Test3;
GO
