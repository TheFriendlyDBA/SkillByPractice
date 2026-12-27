/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. NOT IN with a NULL returns nothing (file 02). NOT IN is safe only with the NULLs removed.
9b. LEAD cannot see a gap before the first row or after the last row. The numbers table can.
9c. ROW_NUMBER breaks an island when one day appears twice. DENSE_RANK does not.
9d. A recursive CTE as number generator: it makes one row at a time.
9e. TEST 1 without OPTION (RECOMPILE): SQL Server does not know the values in the variables.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. Remove the NULLs, and NOT IN works. NOT EXISTS needs no such care. First 1 million numbers.
SELECT COUNT(*) AS MissingNumbers
FROM dbo.Numbers
WHERE n <= 1000000
  AND n NOT IN (SELECT InvoiceNo FROM dbo.Invoices WHERE InvoiceNo IS NOT NULL);
GO

-- 9b. We know that numbers up to 20,000,000 were given out. LEAD does not know that.
SELECT MAX(InvoiceNo)            AS LastNumberFound,
       20000000 - MAX(InvoiceNo) AS MissingAtTheEnd
FROM dbo.Invoices;

SELECT COUNT(*) AS MissingUpTo20Million
FROM dbo.Numbers
WHERE n <= 20000000
  AND NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = n);
GO

-- 9c. One run of four days. The second of March is there twice.
CREATE TABLE #Days (OrderDay date);
INSERT #Days VALUES ('2025-03-01'), ('2025-03-02'), ('2025-03-02'), ('2025-03-03'), ('2025-03-04');

SELECT OrderDay,
       DATEADD(DAY, -ROW_NUMBER() OVER (ORDER BY OrderDay), OrderDay) AS IslandWithRowNumber,
       DATEADD(DAY, -DENSE_RANK() OVER (ORDER BY OrderDay), OrderDay) AS IslandWithDenseRank
FROM #Days
ORDER BY OrderDay;
DROP TABLE #Days;
GO

SET STATISTICS IO, TIME ON;
GO

-- 9d. 100,000 numbers: recursive CTE, then the ROW_NUMBER generator. Compare the logical reads.
DROP TABLE IF EXISTS #Recursive;
GO
WITH Nums AS
(
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM Nums WHERE n < 100000
)
SELECT n INTO #Recursive FROM Nums OPTION (MAXRECURSION 0);
GO
DROP TABLE IF EXISTS #RowNumber;
GO
SELECT TOP (100000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
INTO #RowNumber
FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b;
GO

-- 9e. The query of TEST 1, but without OPTION (RECOMPILE). Compare the CPU time.
DROP TABLE IF EXISTS #NoRecompile;
GO
DECLARE @First int = (SELECT MIN(InvoiceNo) FROM dbo.Invoices),
        @Last  int = (SELECT MAX(InvoiceNo) FROM dbo.Invoices);

SELECT n AS MissingNo
INTO #NoRecompile
FROM dbo.Numbers
WHERE n BETWEEN @First AND @Last
  AND NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = n);
GO
SET STATISTICS IO, TIME OFF;
GO

-- PRACTICE: which store had the longest run of open days, and from when to when?
-- The answer is in file 10. Try it first.
