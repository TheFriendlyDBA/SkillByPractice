/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD IT PART BY PART, on the same 10 invoices as file 02.
Already know LEAD? Skip to file 03.
Step 1. Look at the rows.
Step 2. LEAD: put the next number on the same row.
Step 3. Keep the rows where the next number is not the number plus 1.
Step 4. The gap starts one after this number, and ends one before the next.
Step 5. Islands: number minus ROW_NUMBER stays the same inside one run.
Step 6. Group by that value: one row per run.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (InvoiceNo int);
INSERT #Sample VALUES (1), (2), (3), (5), (6), (9), (10), (11), (12), (15);
GO

-- Step 1. Ten invoices. Look for the holes.
SELECT InvoiceNo
FROM #Sample
ORDER BY InvoiceNo;
GO

-- Step 2. LEAD brings the next number to this row. The last row has no next: NULL.
SELECT InvoiceNo,
       LEAD(InvoiceNo) OVER (ORDER BY InvoiceNo) AS NextNo
FROM #Sample;
GO

-- Step 3. No hole means: next = number + 1. Keep the others.
WITH Pairs AS
(
    SELECT InvoiceNo,
           LEAD(InvoiceNo) OVER (ORDER BY InvoiceNo) AS NextNo
    FROM #Sample
)
SELECT InvoiceNo, NextNo
FROM Pairs
WHERE NextNo > InvoiceNo + 1;
GO

-- Step 4. One row per gap: where it starts, where it ends, how many are missing
WITH Pairs AS
(
    SELECT InvoiceNo,
           LEAD(InvoiceNo) OVER (ORDER BY InvoiceNo) AS NextNo
    FROM #Sample
)
SELECT InvoiceNo + 1          AS GapStart,
       NextNo - 1             AS GapEnd,
       NextNo - InvoiceNo - 1 AS Missing
FROM Pairs
WHERE NextNo > InvoiceNo + 1;
GO

-- Step 5. Islands. Both columns go up by 1 inside a run, so the difference stays the same.
SELECT InvoiceNo,
       ROW_NUMBER() OVER (ORDER BY InvoiceNo)             AS rn,
       InvoiceNo - ROW_NUMBER() OVER (ORDER BY InvoiceNo) AS IslandID
FROM #Sample;
GO

-- Step 6. Group by the difference: one row per run
WITH Marked AS
(
    SELECT InvoiceNo,
           InvoiceNo - ROW_NUMBER() OVER (ORDER BY InvoiceNo) AS IslandID
    FROM #Sample
)
SELECT MIN(InvoiceNo) AS RunStart,
       MAX(InvoiceNo) AS RunEnd,
       COUNT(*)       AS HowMany
FROM Marked
GROUP BY IslandID
ORDER BY RunStart;
GO
DROP TABLE #Sample;
GO
