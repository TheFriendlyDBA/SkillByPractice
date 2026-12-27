/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUE 3, and the answer to the practice question. Small tables, so you can run it anywhere.
9c. PARTITION BY puts all NULLs in one group. Rows without an OrderID look like duplicates, but they are not.
9d. Practice, answer 1: GROUP BY and HAVING.
9e. Practice, answer 2: window functions, when you want to see the whole rows.
*****************************************************************************************/

USE SalesLab;
GO

-- 9c. Three orders have no OrderID yet
DROP TABLE IF EXISTS #Import;
CREATE TABLE #Import (ImportID int PRIMARY KEY, OrderID int, Customer varchar(10), Amount decimal(10,2));
INSERT #Import VALUES
(1, 601, 'Anna', 20), (2, 601, 'Anna', 20), (3, NULL, 'Ben', 35), (4, NULL, 'Carla', 50), (5, NULL, 'David', 80);

SELECT *,
       ROW_NUMBER() OVER (PARTITION BY OrderID
                          ORDER BY ImportID DESC) AS rn
FROM #Import;
GO

-- PRACTICE: orders that were loaded three or more times
DROP TABLE IF EXISTS #Import;
CREATE TABLE #Import (ImportID int PRIMARY KEY, OrderID int, Customer varchar(10), Amount decimal(10,2));
INSERT #Import VALUES
(1, 101, 'Anna', 20), (2, 102, 'Ben', 35), (3, 103, 'Carla', 50), (4, 104, 'David', 80),
(5, 102, 'Ben', 35), (6, 104, 'David', 80), (7, 104, 'David', 80);
GO

-- 9d. Answer 1: one row per order
SELECT OrderID, COUNT(*) AS Copies, MAX(ImportID) AS KeepID
FROM #Import
GROUP BY OrderID
HAVING COUNT(*) >= 3;
GO

-- 9e. Answer 2: the whole rows, with the number of copies next to them
WITH Counted AS
(
    SELECT *,
           COUNT(*)      OVER (PARTITION BY OrderID) AS Copies,
           MAX(ImportID) OVER (PARTITION BY OrderID) AS KeepID
    FROM #Import
)
SELECT *
FROM Counted
WHERE Copies >= 3;
GO
