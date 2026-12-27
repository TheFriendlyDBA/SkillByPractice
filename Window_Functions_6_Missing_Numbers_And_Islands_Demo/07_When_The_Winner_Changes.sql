/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: missing DATES in a report, islands, and LEAD on one core.
7a. LEAD per store: one row per closed period. Good for "when were we closed?"
7b. Calendar: one row per closed day. Good for a report that must show every day, also with 0 orders.
7c. Islands: the longest run of days in a row with an order, for every customer.
    A customer can order twice on one day, so DENSE_RANK, not ROW_NUMBER.
    A side question, so it uses the 2,375 busiest customers: about 1 million orders.
7d. LEAD with MAXDOP 1: on one core it reads the index in order, so the plan has no Sort.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 7a. LEAD, per store
WITH Pairs AS
(
    SELECT StoreID, SaleDate,
           LEAD(SaleDate) OVER (PARTITION BY StoreID ORDER BY SaleDate) AS NextDate
    FROM dbo.StoreDays
)
SELECT StoreID,
       DATEADD(DAY,  1, SaleDate)           AS ClosedFrom,
       DATEADD(DAY, -1, NextDate)           AS ClosedTo,
       DATEDIFF(DAY, SaleDate, NextDate) - 1 AS DaysClosed
FROM Pairs
WHERE NextDate > DATEADD(DAY, 1, SaleDate)
ORDER BY DaysClosed DESC, StoreID, ClosedFrom;
GO

-- 7b. Calendar: every day of February 2025 for store 50, also the closed ones
SELECT c.CalendarDate, ISNULL(d.Orders, 0) AS Orders
FROM dbo.Calendar AS c
LEFT JOIN dbo.StoreDays AS d ON d.SaleDate = c.CalendarDate AND d.StoreID = 50
WHERE c.CalendarDate >= '2025-02-01' AND c.CalendarDate < '2025-03-01'
ORDER BY c.CalendarDate;
GO

-- 7c. Islands on about 1 million orders
DROP TABLE IF EXISTS #Runs;
GO
WITH Marked AS
(
    SELECT CustomerID, CAST(OrderDate AS date) AS OrderDay,
           DATEADD(DAY, -DENSE_RANK() OVER (PARTITION BY CustomerID ORDER BY CAST(OrderDate AS date)),
                   CAST(OrderDate AS date)) AS IslandID
    FROM dbo.Orders
    WHERE CustomerID <= 2375
)
SELECT CustomerID, MIN(OrderDay) AS RunStart, MAX(OrderDay) AS RunEnd,
       DATEDIFF(DAY, MIN(OrderDay), MAX(OrderDay)) + 1 AS DaysInARow
INTO #Runs
FROM Marked
GROUP BY CustomerID, IslandID;
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT COUNT(*) AS Runs, MAX(DaysInARow) AS LongestRun FROM #Runs;
SELECT TOP (10) * FROM #Runs ORDER BY DaysInARow DESC, CustomerID, RunStart;
GO

-- 7d. TEST 2 again, on one core. Slower, but less CPU and almost no memory.
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #OneCore;
GO
WITH Pairs AS
(
    SELECT InvoiceNo,
           LEAD(InvoiceNo) OVER (ORDER BY InvoiceNo) AS NextNo
    FROM dbo.Invoices
    WHERE InvoiceNo IS NOT NULL
)
SELECT InvoiceNo + 1          AS GapStart,
       NextNo - 1             AS GapEnd,
       NextNo - InvoiceNo - 1 AS Missing
INTO #OneCore
FROM Pairs
WHERE NextNo > InvoiceNo + 1
OPTION (MAXDOP 1);
GO
SET STATISTICS IO, TIME OFF;
GO
