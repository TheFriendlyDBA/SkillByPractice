/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

We had 500,000 duplicate rows. The first delete removed 1,500,000. One million of them were real orders.

PROBLEM:  an import job loaded some orders again. Remove the duplicates, keep one row of each order.
SYMPTOMS: totals are too high, and a "looks right" delete removes real orders.
2a. How many duplicates are there?
2b. The usual idea: same customer and same time means duplicate. Count first, delete nothing.
2c. The right question: which columns make a row the same? Here only OrderID.
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Rows, real orders, duplicates
SELECT COUNT(*)                            AS AllRows,
       COUNT(DISTINCT OrderID)             AS RealOrders,
       COUNT(*) - COUNT(DISTINCT OrderID)  AS Duplicates
FROM dbo.OrderImport;
GO

-- 2b. Same customer, same time = duplicate? Look before you delete
WITH Numbered AS
(
    SELECT OrderID,
           ROW_NUMBER() OVER (PARTITION BY CustomerID, OrderDate
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
),
PerOrder AS
(
    SELECT OrderID,
           SUM(CASE WHEN rn > 1 THEN 1 ELSE 0 END) AS RowsDeleted,
           MIN(rn)                                 AS BestRn
    FROM Numbered
    GROUP BY OrderID
)
SELECT SUM(RowsDeleted)                             AS WouldDelete,
       SUM(CASE WHEN BestRn > 1 THEN 1 ELSE 0 END)  AS RealOrdersLost
FROM PerOrder;
GO

-- 2c. The same check with the right column
WITH Numbered AS
(
    SELECT OrderID,
           ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
),
PerOrder AS
(
    SELECT OrderID,
           SUM(CASE WHEN rn > 1 THEN 1 ELSE 0 END) AS RowsDeleted,
           MIN(rn)                                 AS BestRn
    FROM Numbered
    GROUP BY OrderID
)
SELECT SUM(RowsDeleted)                             AS WouldDelete,
       SUM(CASE WHEN BestRn > 1 THEN 1 ELSE 0 END)  AS RealOrdersLost
FROM PerOrder;
GO
