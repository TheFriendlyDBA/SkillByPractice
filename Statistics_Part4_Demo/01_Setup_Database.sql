/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Creates database SupportDemo (about 3 GB): 20 million orders and 100,003 customers.
Parts 2, 3 and 4 of the statistics series use the same database.
Start every part with a fresh database: run 99_Cleanup.sql, then this script.
Works on SQL Server 2017 and later.
*****************************************************************************************/
USE master;
GO
CREATE DATABASE SupportDemo;
GO
ALTER DATABASE SupportDemo SET RECOVERY SIMPLE;
GO
USE SupportDemo;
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
CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
GO
-- 100,003 customers, about 200 orders each
CREATE TABLE dbo.Customers
(
    CustomerID   int          NOT NULL PRIMARY KEY,
    CustomerName varchar(50)  NOT NULL,
    Email        varchar(100) NOT NULL
);

INSERT dbo.Customers (CustomerID, CustomerName, Email)
SELECT n, CONCAT('Customer ', n), CONCAT('customer', n, '@example.com')
FROM (SELECT TOP (100003) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
      FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b) AS x;
GO
SELECT COUNT(*) AS Orders FROM dbo.Orders;
SELECT COUNT(*) AS Customers FROM dbo.Customers;
GO
