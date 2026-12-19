/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the SargDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database.

Data:
  dbo.Customers  200,000 customers. Email is varchar(100), e.g. zoe.104@example.com
  dbo.Orders     2,000,000 orders from 2022-01-01 to 2026-12-31
                 OrderDate datetime2(0), Amount 1.00 to 10,000.00,
                 ShipCode like 'X12' (about 10% NULL)
Indexes: one on each column we filter on (OrderDate, Amount, ShipCode, Email).
Takes about 30-60 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('SargDemo') IS NOT NULL
BEGIN
    ALTER DATABASE SargDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SargDemo;
END
GO

CREATE DATABASE SargDemo;
GO
ALTER DATABASE SargDemo SET RECOVERY SIMPLE;
GO
ALTER DATABASE SargDemo SET QUERY_STORE = ON
(
    OPERATION_MODE = READ_WRITE,
    QUERY_CAPTURE_MODE = ALL,
    INTERVAL_LENGTH_MINUTES = 1,
    DATA_FLUSH_INTERVAL_SECONDS = 60
);
GO

USE SargDemo;
GO

CREATE TABLE dbo.Customers
(
    CustomerID int          NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    Email      varchar(100) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    FullName   varchar(100) NOT NULL
);

CREATE TABLE dbo.Orders
(
    OrderID    int           NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID int           NOT NULL,
    OrderDate  datetime2(0)  NOT NULL,
    Amount     decimal(10,2) NOT NULL,
    ShipCode   varchar(10)   NULL,
    Notes      char(200)     NOT NULL DEFAULT ''   -- makes each row wide, like a real table
);
GO

-- Numbers 1 to 2,000,000
WITH n AS
(
    SELECT TOP (2000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
SELECT i INTO #n FROM n;

-- 200,000 customers: 20 first names x 10,000 numbers
INSERT dbo.Customers (CustomerID, Email, FullName)
SELECT i,
       f.name + '.' + CAST((i - 1) / 20 + 1 AS varchar(10)) + '@example.com',
       f.name + ' Customer ' + CAST(i AS varchar(10))
FROM #n
CROSS APPLY (SELECT CHOOSE((i - 1) % 20 + 1,
        'alice','bob','carol','dave','emma','frank','grace','henry','isla','jack',
        'kate','liam','mia','noah','olivia','paul','quinn','ruby','sam','zoe') AS name) f
WHERE i <= 200000;

-- 2,000,000 orders spread over 5 years
INSERT dbo.Orders (OrderID, CustomerID, OrderDate, Amount, ShipCode)
SELECT i,
       (i * 7919) % 200000 + 1,
       DATEADD(SECOND, (i * 104729) % 86400,
           DATEADD(DAY, (i * 31) % 1826, CAST('2022-01-01' AS datetime2(0)))),
       CAST(((i * 2654435761) % 999900) / 100.0 + 1 AS decimal(10,2)),
       CASE WHEN i % 10 = 0 THEN NULL
            ELSE CHAR(65 + ((i * 40503) % 2600) / 100)
               + RIGHT('0' + CAST((i * 40503) % 100 AS varchar(2)), 2) END
FROM #n;

DROP TABLE #n;
GO

CREATE INDEX IX_Orders_OrderDate ON dbo.Orders (OrderDate) INCLUDE (Amount);
CREATE INDEX IX_Orders_Amount    ON dbo.Orders (Amount);
CREATE INDEX IX_Orders_ShipCode  ON dbo.Orders (ShipCode);
CREATE INDEX IX_Customers_Email  ON dbo.Customers (Email);
GO

-- Check: row counts
SELECT 'Customers' AS TableName, COUNT(*) AS RowCnt FROM dbo.Customers
UNION ALL
SELECT 'Orders', COUNT(*) FROM dbo.Orders;
GO
