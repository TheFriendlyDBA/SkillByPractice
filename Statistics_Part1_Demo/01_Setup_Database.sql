/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Creates database StatisticsDemo (about 2 GB): 20 million orders, and a small table with 1,000 order lines.
Works on SQL Server 2017 and later.
*****************************************************************************************/
USE master;
GO
CREATE DATABASE StatisticsDemo;
GO
ALTER DATABASE StatisticsDemo SET RECOVERY SIMPLE;
GO
USE StatisticsDemo;
GO
CREATE TABLE dbo.Orders
(
    OrderID    int           NOT NULL,
    CustomerID int           NOT NULL,
    Status     varchar(20)   NOT NULL,
    OrderDate  date          NOT NULL,
    OrderTotal decimal(9, 2) NOT NULL,
    Notes      char(50)      NOT NULL
);
GO
-- 20 million orders. Only 50 are Pending, and 93 percent are Delivered.
INSERT dbo.Orders WITH (TABLOCK) (OrderID, CustomerID, Status, OrderDate, OrderTotal, Notes)
SELECT n,
       n * 37 % 100003 + 1,
       CASE WHEN n % 400000 = 7 THEN 'Pending'
            WHEN n % 100 = 1    THEN 'Processing'
            WHEN n % 100 = 2    THEN 'Cancelled'
            WHEN n % 20  = 3    THEN 'Shipped'
            ELSE 'Delivered' END,
       DATEADD(DAY, n / 11000, '2022-01-01'),
       n % 50000 / 100.0,
       ''
FROM (SELECT TOP (20000000) CONVERT(bigint, ROW_NUMBER() OVER (ORDER BY (SELECT NULL))) AS n
      FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b CROSS JOIN sys.all_columns AS c) AS x;

ALTER TABLE dbo.Orders ADD CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED (OrderID);
GO
-- 1,000 order lines, small enough to check by hand
CREATE TABLE dbo.OrderLines (LineID int IDENTITY PRIMARY KEY, Quantity int NOT NULL);

INSERT dbo.OrderLines (Quantity)
SELECT q.Quantity
FROM (SELECT 10 AS Quantity, 100 AS Lines
      UNION ALL SELECT 20, 200
      UNION ALL SELECT 30, 150
      UNION ALL SELECT 40, 100
      UNION ALL SELECT v.number, 10 FROM master.dbo.spt_values AS v WHERE v.type = 'P' AND v.number BETWEEN 11 AND 19
      UNION ALL SELECT v.number, 20 FROM master.dbo.spt_values AS v WHERE v.type = 'P' AND v.number BETWEEN 21 AND 29
      UNION ALL SELECT v.number, 20 FROM master.dbo.spt_values AS v WHERE v.type = 'P' AND v.number BETWEEN 31 AND 39) AS q
JOIN master.dbo.spt_values AS r ON r.type = 'P' AND r.number BETWEEN 1 AND q.Lines;
GO
SELECT COUNT(*) AS Orders FROM dbo.Orders;
SELECT COUNT(*) AS OrderLines FROM dbo.OrderLines;
GO
