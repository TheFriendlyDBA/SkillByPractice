/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE ANSWER: the longest run of open days, for every store.
Question: which store had the longest run of open days, and from when to when?
Try it first. Hint: steps 5 and 6 of file 02b, with PARTITION BY StoreID.
StoreDays has one row per store and day, so ROW_NUMBER is safe here.
*****************************************************************************************/

USE SalesLab;
GO

WITH Marked AS
(
    SELECT StoreID, SaleDate,
           DATEADD(DAY, -ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY SaleDate), SaleDate) AS IslandID
    FROM dbo.StoreDays
)
SELECT TOP (10) StoreID,
       MIN(SaleDate) AS OpenFrom,
       MAX(SaleDate) AS OpenTo,
       COUNT(*)      AS DaysInARow
FROM Marked
GROUP BY StoreID, IslandID
ORDER BY DaysInARow DESC, StoreID, OpenFrom;
GO
