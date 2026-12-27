/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: LEAD. Put the next number on the same row, and keep the rows with a jump.
Returns one row for each gap, not for each number. No second table needed.
The WHERE removes the draft (NULL): otherwise it sorts first and is not a number at all.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test2;
GO
WITH Pairs AS
(
    SELECT InvoiceNo,
           LEAD(InvoiceNo) OVER (ORDER BY InvoiceNo) AS NextNo
    FROM dbo.Invoices
    WHERE InvoiceNo IS NOT NULL
)
SELECT InvoiceNo + 1          AS GapStart,
       NextNo - 1             AS GapEnd,
       NextNo - InvoiceNo - 1 AS Missing
INTO #Test2
FROM Pairs
WHERE NextNo > InvoiceNo + 1;
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT COUNT(*) AS Gaps, SUM(Missing) AS MissingNumbers, MAX(Missing) AS LongestGap FROM #Test2;
SELECT TOP (10) * FROM #Test2 ORDER BY Missing DESC, GapStart;
GO
