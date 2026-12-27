/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: do the approaches agree? All three queries again, in one window, then we compare.
TEST 2 returns gaps, the others return numbers. So we open the gaps into numbers first.
GENERATE_SERIES runs only on SQL Server 2022 and later. On older versions TEST 3 is skipped.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Test1, #Test2, #Test2Numbers, #Test3;
CREATE TABLE #Test3 (MissingNo int NOT NULL);
GO
-- TEST 1: numbers table
DECLARE @First int = (SELECT MIN(InvoiceNo) FROM dbo.Invoices),
        @Last  int = (SELECT MAX(InvoiceNo) FROM dbo.Invoices);

SELECT n AS MissingNo
INTO #Test1
FROM dbo.Numbers
WHERE n BETWEEN @First AND @Last
  AND NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = n)
OPTION (RECOMPILE);   -- lets SQL Server see the values in @First and @Last
GO
-- TEST 2: LEAD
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
-- TEST 3: GENERATE_SERIES, only on SQL Server 2022 and later.
-- We build the query as text, so the first and the last number are written in it.
DECLARE @First int = (SELECT MIN(InvoiceNo) FROM dbo.Invoices),
        @Last  int = (SELECT MAX(InvoiceNo) FROM dbo.Invoices);
DECLARE @sql nvarchar(max) = N'
INSERT #Test3 WITH (TABLOCK) (MissingNo)
SELECT s.value
FROM GENERATE_SERIES(' + CAST(@First AS nvarchar(10)) + N', ' + CAST(@Last AS nvarchar(10)) + N') AS s
WHERE NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = s.value);';

IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 16
    EXEC sys.sp_executesql @sql;
GO

-- Open the gaps of TEST 2 into single numbers
SELECT n.n AS MissingNo
INTO #Test2Numbers
FROM #Test2 AS t
JOIN dbo.Numbers AS n ON n.n BETWEEN t.GapStart AND t.GapEnd;
GO

-- The same count, and nothing left over either way
SELECT (SELECT COUNT(*) FROM #Test1)        AS Test1_Rows,
       (SELECT COUNT(*) FROM #Test2Numbers) AS Test2_Rows,
       (SELECT COUNT(*) FROM #Test3)        AS Test3_Rows,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test1 EXCEPT SELECT * FROM #Test2Numbers) AS a) AS In1_Not2,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test2Numbers EXCEPT SELECT * FROM #Test1) AS b) AS In2_Not1,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test3 EXCEPT SELECT * FROM #Test1) AS c)        AS In3_Not1;
GO
