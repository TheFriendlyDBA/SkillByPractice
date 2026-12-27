/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE ANSWER: fill the blanks before the first price with the NEXT known price.
Try it yourself first. Hint: which direction must the window look?
SQL Server 2022 and later.
Step 1. LAST_VALUE looks back. FIRST_VALUE, from the current row to the end, looks forward.
Step 2. Look back first. Only when there is nothing behind us, look forward.
Be careful: a price from the future is a guess. Mark these rows in a real report.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (ProductID int, PriceDate date, Price decimal(10,2) NULL, PRIMARY KEY (ProductID, PriceDate));
INSERT #Sample VALUES
(1, '2025-01-01', 20), (1, '2025-01-02', NULL), (1, '2025-01-03', NULL), (1, '2025-01-04', 18), (1, '2025-01-05', NULL),
(2, '2025-01-01', NULL), (2, '2025-01-02', 50), (2, '2025-01-03', NULL), (2, '2025-01-04', 55), (2, '2025-01-05', NULL);
GO

-- Step 1. Look forward only: product 1, January 2 now gets 18, the price of January 4
SELECT ProductID, PriceDate, Price,
       FIRST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                             ORDER BY PriceDate
                                             ROWS BETWEEN CURRENT ROW
                                                      AND UNBOUNDED FOLLOWING) AS NextPrice
FROM #Sample
ORDER BY ProductID, PriceDate;
GO

-- Step 2. Back first, forward only when there is nothing behind us
SELECT ProductID, PriceDate, Price,
       COALESCE(LAST_VALUE(Price)  IGNORE NULLS OVER (PARTITION BY ProductID
                                                      ORDER BY PriceDate
                                                      ROWS UNBOUNDED PRECEDING),
                FIRST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                                      ORDER BY PriceDate
                                                      ROWS BETWEEN CURRENT ROW
                                                               AND UNBOUNDED FOLLOWING)) AS FilledPrice
FROM #Sample
ORDER BY ProductID, PriceDate;
GO
DROP TABLE #Sample;
GO
