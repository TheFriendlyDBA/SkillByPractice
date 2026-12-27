/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: needs the SalesLab database from Video 1 (Orders, 20 million rows). Safe to re-run.
Works on SQL Server 2017 and later. Uses no index of the other videos.
  dbo.SalesMonths       the calendar: one row per month, 2021 to 2025.
  dbo.CustomerMonths    one row per customer and month WITH orders. A month without orders has no row.
  dbo.CustomerMonths1M  the first customers of that table, about 1 million rows, for the side tests.
  dbo.StoreDailySales   one row per store and day. Every day is there.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.CustomerMonths1M, dbo.CustomerMonths, dbo.StoreDailySales, dbo.SalesMonths;
GO
CREATE TABLE dbo.SalesMonths (MonthStart date NOT NULL CONSTRAINT PK_SalesMonths PRIMARY KEY);
INSERT dbo.SalesMonths (MonthStart)
SELECT DATEADD(MONTH, n, '2021-01-01')
FROM (SELECT TOP (60) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS int) - 1 AS n FROM sys.all_columns) AS x;
GO
CREATE TABLE dbo.CustomerMonths
(
    CustomerID int           NOT NULL,
    MonthStart date          NOT NULL,
    Sales      decimal(12,2) NOT NULL,
    CONSTRAINT PK_CustomerMonths PRIMARY KEY CLUSTERED (CustomerID, MonthStart)   -- partition column, then order column
);
INSERT dbo.CustomerMonths WITH (TABLOCK) (CustomerID, MonthStart, Sales)
SELECT CustomerID, DATEFROMPARTS(YEAR(OrderDate), MONTH(OrderDate), 1), SUM(Amount)
FROM dbo.Orders
GROUP BY CustomerID, DATEFROMPARTS(YEAR(OrderDate), MONTH(OrderDate), 1);
GO
CREATE TABLE dbo.CustomerMonths1M
(
    CustomerID int           NOT NULL,
    MonthStart date          NOT NULL,
    Sales      decimal(12,2) NOT NULL,
    CONSTRAINT PK_CustomerMonths1M PRIMARY KEY CLUSTERED (CustomerID, MonthStart)
);
INSERT dbo.CustomerMonths1M WITH (TABLOCK) (CustomerID, MonthStart, Sales)
SELECT CustomerID, MonthStart, Sales
FROM dbo.CustomerMonths
WHERE CustomerID <= (SELECT MAX(CustomerID)            -- whole customers only
                     FROM (SELECT TOP (1000000) CustomerID FROM dbo.CustomerMonths ORDER BY CustomerID, MonthStart) AS x);
GO
CREATE TABLE dbo.StoreDailySales
(
    StoreID  int           NOT NULL,
    SaleDate date          NOT NULL,
    Sales    decimal(12,2) NOT NULL,
    CONSTRAINT PK_StoreDailySales PRIMARY KEY CLUSTERED (StoreID, SaleDate)
);
INSERT dbo.StoreDailySales WITH (TABLOCK) (StoreID, SaleDate, Sales)
SELECT StoreID, CAST(OrderDate AS date), SUM(Amount)
FROM dbo.Orders
GROUP BY StoreID, CAST(OrderDate AS date);
GO
UPDATE STATISTICS dbo.CustomerMonths WITH FULLSCAN;
UPDATE STATISTICS dbo.CustomerMonths1M WITH FULLSCAN;
UPDATE STATISTICS dbo.StoreDailySales WITH FULLSCAN;
GO
SELECT (SELECT COUNT(*) FROM dbo.SalesMonths) AS SalesMonths,
       (SELECT COUNT(*) FROM dbo.CustomerMonths) AS CustomerMonths,
       (SELECT COUNT(DISTINCT CustomerID) FROM dbo.CustomerMonths) AS Customers,
       (SELECT COUNT(*) FROM dbo.CustomerMonths1M) AS CustomerMonths1M,
       (SELECT COUNT(*) FROM dbo.StoreDailySales) AS StoreDailySales,
       (SELECT COUNT(DISTINCT StoreID) * COUNT(DISTINCT SaleDate) FROM dbo.StoreDailySales) AS StoreDailySalesIfComplete;
GO
