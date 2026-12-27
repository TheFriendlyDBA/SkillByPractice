/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD IT PART BY PART, on ten quarters.
Already know LAG? Skip to file 03.
Step 1. Look at the rows. One quarter is missing.
Step 2. LAG 1: the row before.
Step 3. LAG 4: four rows before. Not always the same quarter last year.
Step 4. A quick fix: keep the number only if the quarter is right. Safe, but it loses good numbers.
Step 5. A calendar gives the missing quarter a row, with amount 0.
Step 6. Now LAG 4 is right, and SUM OVER adds the total to date.
Step 7. The growth in percent.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (QuarterStart date PRIMARY KEY, Amount int NOT NULL);
INSERT #Sample VALUES
('2023-01-01', 100), ('2023-04-01', 110), ('2023-07-01', 120), ('2023-10-01', 130),
('2024-01-01', 140),                      ('2024-07-01', 160), ('2024-10-01', 170),
('2025-01-01', 180), ('2025-04-01', 190), ('2025-07-01', 200);
GO

-- Step 1. Ten rows, but 11 quarters. 2024 Q2 is missing.
SELECT QuarterStart, Amount
FROM #Sample
ORDER BY QuarterStart;
GO

-- Step 2. LAG 1: the amount of the row before
SELECT QuarterStart, Amount,
       LAG(Amount, 1) OVER (ORDER BY QuarterStart) AS RowBefore
FROM #Sample
ORDER BY QuarterStart;
GO

-- Step 3. LAG 4: four rows before. After the gap, it lands on the wrong quarter.
SELECT QuarterStart, Amount,
       LAG(Amount, 4)       OVER (ORDER BY QuarterStart) AS LastYear,
       LAG(QuarterStart, 4) OVER (ORDER BY QuarterStart) AS ComparedWith
FROM #Sample
ORDER BY QuarterStart;
GO

-- Step 4. The quick fix: check the date first. No wrong numbers now, but 2024 Q3 has a
--         real last year (120), and we lost it.
WITH Compared AS
(
    SELECT QuarterStart, Amount,
           LAG(Amount, 4)       OVER (ORDER BY QuarterStart) AS LastYear,
           LAG(QuarterStart, 4) OVER (ORDER BY QuarterStart) AS ComparedWith
    FROM #Sample
)
SELECT QuarterStart, Amount,
       CASE WHEN ComparedWith = DATEADD(YEAR, -1, QuarterStart) THEN LastYear END AS LastYear
FROM Compared
ORDER BY QuarterStart;
GO

-- Step 5. Start from a list of ALL quarters. The missing one gets a row, with amount 0.
SELECT q.QuarterStart, ISNULL(s.Amount, 0) AS Amount
FROM (VALUES ('2023-01-01'),('2023-04-01'),('2023-07-01'),('2023-10-01'),
                 ('2024-01-01'),('2024-04-01'),('2024-07-01'),('2024-10-01'),
                 ('2025-01-01'),('2025-04-01'),('2025-07-01')) AS q (QuarterStart)
LEFT JOIN #Sample AS s ON s.QuarterStart = q.QuarterStart
ORDER BY q.QuarterStart;
GO

-- Step 6. Now four rows back is always the same quarter last year.
WITH Filled AS
(
    SELECT CAST(q.QuarterStart AS date) AS QuarterStart, ISNULL(s.Amount, 0) AS Amount
    FROM (VALUES ('2023-01-01'),('2023-04-01'),('2023-07-01'),('2023-10-01'),
                     ('2024-01-01'),('2024-04-01'),('2024-07-01'),('2024-10-01'),
                     ('2025-01-01'),('2025-04-01'),('2025-07-01')) AS q (QuarterStart)
    LEFT JOIN #Sample AS s ON s.QuarterStart = q.QuarterStart
)
SELECT QuarterStart, Amount,
       LAG(Amount, 4)       OVER (ORDER BY QuarterStart) AS LastYear,
       LAG(QuarterStart, 4) OVER (ORDER BY QuarterStart) AS ComparedWith,
       SUM(Amount) OVER (PARTITION BY YEAR(QuarterStart) ORDER BY QuarterStart
                         ROWS UNBOUNDED PRECEDING)       AS YearToDate
FROM Filled
ORDER BY QuarterStart;
GO

-- Step 7. Growth in percent. 100.0 avoids integer division, NULLIF avoids divide by zero.
WITH Filled AS
(
    SELECT CAST(q.QuarterStart AS date) AS QuarterStart, ISNULL(s.Amount, 0) AS Amount
    FROM (VALUES ('2023-01-01'),('2023-04-01'),('2023-07-01'),('2023-10-01'),
                     ('2024-01-01'),('2024-04-01'),('2024-07-01'),('2024-10-01'),
                     ('2025-01-01'),('2025-04-01'),('2025-07-01')) AS q (QuarterStart)
    LEFT JOIN #Sample AS s ON s.QuarterStart = q.QuarterStart
),
Compared AS
(
    SELECT QuarterStart, Amount, LAG(Amount, 4) OVER (ORDER BY QuarterStart) AS LastYear
    FROM Filled
)
SELECT QuarterStart, Amount, LastYear,
       CAST(100.0 * (Amount - LastYear) / NULLIF(LastYear, 0) AS decimal(9,1)) AS GrowthPercent
FROM Compared
ORDER BY QuarterStart;
GO
DROP TABLE #Sample;
GO
