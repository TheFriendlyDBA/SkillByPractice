/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD IT PART BY PART, on the same 10 rows as file 02.
Already know LAST_VALUE? Skip to file 03.
Step 1. Look at the rows.
Step 2. LAST_VALUE and ORDER BY: it returns the row's own price, so the blanks stay.
Step 3. IGNORE NULLS: skip the blanks. But product 2 now starts with a price of product 1.
Step 4. PARTITION BY: every product keeps its own prices. Done, on SQL Server 2022 and later.
Before SQL Server 2022 there is no IGNORE NULLS. Two steps do the same:
Step 5. On every row, write the date of the last known price.
Step 6. Rows with the same date belong together, and only one of them has a price: MAX finds it.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (ProductID int, PriceDate date, Price decimal(10,2) NULL, PRIMARY KEY (ProductID, PriceDate));
INSERT #Sample VALUES
(1, '2025-01-01', 20), (1, '2025-01-02', NULL), (1, '2025-01-03', NULL), (1, '2025-01-04', 18), (1, '2025-01-05', NULL),
(2, '2025-01-01', NULL), (2, '2025-01-02', 50), (2, '2025-01-03', NULL), (2, '2025-01-04', 55), (2, '2025-01-05', NULL);
GO

-- Step 1. Two products, five days
SELECT ProductID, PriceDate, Price
FROM #Sample
ORDER BY ProductID, PriceDate;
GO

-- Step 2. LAST_VALUE: the last row we have seen is the row itself
SELECT ProductID, PriceDate, Price,
       LAST_VALUE(Price) OVER (ORDER BY ProductID, PriceDate
                               ROWS UNBOUNDED PRECEDING) AS FilledPrice
FROM #Sample
ORDER BY ProductID, PriceDate;
GO

-- Step 3. IGNORE NULLS (SQL Server 2022 and later): the last price that is not blank
SELECT ProductID, PriceDate, Price,
       LAST_VALUE(Price) IGNORE NULLS OVER (ORDER BY ProductID, PriceDate
                                            ROWS UNBOUNDED PRECEDING) AS FilledPrice
FROM #Sample
ORDER BY ProductID, PriceDate;
GO

-- Step 4. PARTITION BY: start again for every product
SELECT ProductID, PriceDate, Price,
       LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                            ORDER BY PriceDate
                                            ROWS UNBOUNDED PRECEDING) AS FilledPrice
FROM #Sample
ORDER BY ProductID, PriceDate;
GO

-- Step 5. Older versions: the date of the last known price
SELECT ProductID, PriceDate, Price,
       MAX(CASE WHEN Price IS NOT NULL THEN PriceDate END)
           OVER (PARTITION BY ProductID ORDER BY PriceDate
                 ROWS UNBOUNDED PRECEDING) AS KnownDate
FROM #Sample
ORDER BY ProductID, PriceDate;
GO

-- Step 6. Each group has one price: MAX gives it to every row of the group
WITH Marked AS
(
    SELECT ProductID, PriceDate, Price,
           MAX(CASE WHEN Price IS NOT NULL THEN PriceDate END)
               OVER (PARTITION BY ProductID ORDER BY PriceDate
                     ROWS UNBOUNDED PRECEDING) AS KnownDate
    FROM #Sample
)
SELECT ProductID, PriceDate, Price, KnownDate,
       MAX(Price) OVER (PARTITION BY ProductID, KnownDate) AS FilledPrice
FROM Marked
ORDER BY ProductID, PriceDate;
GO
DROP TABLE #Sample;
GO
