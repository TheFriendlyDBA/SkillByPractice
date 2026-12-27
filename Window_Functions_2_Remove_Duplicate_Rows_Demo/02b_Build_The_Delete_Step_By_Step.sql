/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD THE DELETE PART BY PART, on 7 rows. Already know it? Skip to file 03.
Step 1. Look at the rows: order 102 was loaded two times, order 104 three times.
Step 2. DISTINCT with ROW_NUMBER removes nothing: the number makes every row different.
Step 3. PARTITION BY the columns that make a row the same. ORDER BY decides which copy stays.
Step 4. Look at the rows you are going to delete.
Step 5. Change SELECT to DELETE. You delete from the numbered list, and the rows leave the table.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Import;
CREATE TABLE #Import (ImportID int PRIMARY KEY, OrderID int, CustomerID int, OrderDate datetime2(0), Amount decimal(10,2));
INSERT #Import VALUES
(1, 101, 7, '2026-01-04 09:00', 20), (2, 102, 7, '2026-01-04 10:15', 35), (3, 103, 7, '2026-01-04 10:15', 50),
(4, 104, 9, '2026-01-04 11:30', 80), (5, 102, 7, '2026-01-04 10:15', 35), (6, 104, 9, '2026-01-04 11:30', 80),
(7, 104, 9, '2026-01-04 11:30', 80);
GO

-- Step 1. Seven rows, but only four orders
SELECT * FROM #Import ORDER BY OrderID, ImportID;
GO

-- Step 2. DISTINCT removes nothing here: seven rows again
SELECT DISTINCT OrderID, CustomerID, OrderDate, Amount,
       ROW_NUMBER() OVER (ORDER BY OrderID) AS rn
FROM #Import;
GO

-- Step 3. One list per order, the newest copy is number 1
SELECT *,
       ROW_NUMBER() OVER (PARTITION BY OrderID
                          ORDER BY ImportID DESC) AS rn
FROM #Import
ORDER BY OrderID, rn;
GO

-- Step 4. Look first: these rows will go
WITH Numbered AS
(
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM #Import
)
SELECT * FROM Numbered
WHERE rn > 1;
GO

-- Step 5. The same query, with DELETE
WITH Numbered AS
(
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM #Import
)
DELETE FROM Numbered
WHERE rn > 1;

SELECT * FROM #Import ORDER BY OrderID;
GO
DROP TABLE #Import;
GO
