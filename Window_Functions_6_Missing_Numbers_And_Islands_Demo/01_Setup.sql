/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: adds this video's tables to the SalesLab database (made by Video 1's 01_Setup_Database.sql).
Safe to re-run. Works on SQL Server 2017 and later.
  dbo.Invoices   one invoice for almost every order. Some invoice numbers are missing on purpose:
                 single numbers, blocks, and the last 100. One draft has no number yet (NULL).
  dbo.Numbers    1 to 20,000,000. One column, one row per number.
  dbo.StoreDays  one row per store and day with sales. Some days are missing on purpose.
  dbo.Calendar   one row per day, 2021 to 2025.
Index: one on InvoiceNo.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.Invoices, dbo.Numbers, dbo.StoreDays, dbo.Calendar;
GO

CREATE TABLE dbo.Invoices
(
    InvoiceID   int           NOT NULL CONSTRAINT PK_Invoices PRIMARY KEY CLUSTERED,
    InvoiceNo   int           NULL,            -- a draft has no number yet
    StoreID     int           NOT NULL,
    InvoiceDate datetime2(0)  NOT NULL,
    Amount      decimal(10,2) NOT NULL
);

INSERT dbo.Invoices WITH (TABLOCK) (InvoiceID, InvoiceNo, StoreID, InvoiceDate, Amount)
SELECT OrderID + 5000000, OrderID, StoreID, OrderDate, Amount
FROM dbo.Orders
WHERE OrderID % 9973 <> 0                                                              -- single numbers
  AND NOT (OrderID % 1000000 BETWEEN 500000 AND 500000 + 37 * (OrderID / 1000000))     -- blocks
  AND OrderID <= 19999900;                                                             -- the last 100

INSERT dbo.Invoices VALUES (25000001, NULL, 1, '2025-12-31 18:00', 75.00);             -- one draft
GO
CREATE INDEX IX_Invoices_InvoiceNo ON dbo.Invoices (InvoiceNo);
GO

CREATE TABLE dbo.Numbers (n int NOT NULL CONSTRAINT PK_Numbers PRIMARY KEY CLUSTERED);

INSERT dbo.Numbers WITH (TABLOCK) (n)
SELECT TOP (20000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL))
FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b CROSS JOIN sys.all_columns AS c;
GO

CREATE TABLE dbo.Calendar (CalendarDate date NOT NULL CONSTRAINT PK_Calendar PRIMARY KEY CLUSTERED);

INSERT dbo.Calendar (CalendarDate)
SELECT DATEADD(DAY, n - 1, CAST('2021-01-01' AS date))
FROM dbo.Numbers
WHERE n <= DATEDIFF(DAY, '2021-01-01', '2026-01-01');
GO

CREATE TABLE dbo.StoreDays
(
    StoreID  int  NOT NULL,
    SaleDate date NOT NULL,
    Orders   int  NOT NULL,
    CONSTRAINT PK_StoreDays PRIMARY KEY CLUSTERED (StoreID, SaleDate)
);

INSERT dbo.StoreDays WITH (TABLOCK) (StoreID, SaleDate, Orders)
SELECT StoreID, CAST(OrderDate AS date), COUNT(*)
FROM dbo.Orders
WHERE (StoreID * 7 + DATEDIFF(DAY, '2021-01-01', OrderDate)) % (61 + (StoreID * 37 + YEAR(OrderDate) * 53) % 211) <> 0   -- closed one day
  AND NOT (StoreID % 50 = 0 AND OrderDate >= '2025-02-03' AND OrderDate < '2025-02-17')   -- closed two weeks
GROUP BY StoreID, CAST(OrderDate AS date);
GO

UPDATE STATISTICS dbo.Invoices  WITH FULLSCAN;
UPDATE STATISTICS dbo.Numbers   WITH FULLSCAN;
UPDATE STATISTICS dbo.StoreDays WITH FULLSCAN;
UPDATE STATISTICS dbo.Calendar  WITH FULLSCAN;
GO

-- What we built
SELECT COUNT(*) AS Invoices, COUNT(InvoiceNo) AS WithNumber,
       MIN(InvoiceNo) AS FirstNo, MAX(InvoiceNo) AS LastNo
FROM dbo.Invoices;

SELECT t.name AS TableName, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.tables AS t ON t.object_id = p.object_id
WHERE t.name IN ('Invoices', 'Numbers', 'StoreDays', 'Calendar')
GROUP BY t.name;
GO
