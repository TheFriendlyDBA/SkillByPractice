/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIRST LOOK: how many copies does each order have? This only reads, it changes nothing.
2d. GROUP BY with HAVING shows the orders that are there more than one time.
2e. Count the counts: how many orders have 1 copy, 2 copies, 3 copies?
*****************************************************************************************/

USE SalesLab;
GO

-- 2d. Five orders that are there more than one time
SELECT TOP (5) OrderID, COUNT(*) AS Copies,
       MIN(ImportID) AS OldestCopy, MAX(ImportID) AS NewestCopy
FROM dbo.OrderImport
GROUP BY OrderID
HAVING COUNT(*) > 1
ORDER BY OrderID;
GO

-- 2e. How many orders have 1 copy, 2 copies, 3 copies?
SELECT Copies, COUNT(*) AS Orders, SUM(Copies - 1) AS RowsToDelete
FROM
(
    SELECT OrderID, COUNT(*) AS Copies
    FROM dbo.OrderImport
    GROUP BY OrderID
) AS x
GROUP BY Copies
ORDER BY Copies;
GO
