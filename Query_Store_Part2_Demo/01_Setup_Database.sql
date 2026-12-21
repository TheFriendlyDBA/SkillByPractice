/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the QueryStoreDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database. Works on SQL Server 2017 and later
(Query Store itself exists from SQL Server 2016).

Data:
  dbo.Customers  40,002 customers.
  dbo.Orders     1,000,001 orders, wide rows (a 200-byte filler), so a full scan costs real work.
                 Customer 1 is a big reseller: 200,000 orders.
                 Customers 2 to 40,001 are normal buyers: 20 orders each.
                 Customer 40,002 is a tiny shop with 1 order (the skew PSP needs in section H, 2022+).
Indexes: Orders has an index on CustomerID that does NOT cover the query,
         so a few rows = seek + key lookup (fast), many rows = full scan.

Procedures (the workload in 03, 04 and 05 calls these):
  dbo.GetCustomerOrders @CustomerID   orders for one customer (parameter sensitive)
  dbo.SalesByMonth      @Year         sales per month (CPU + memory grant)
  dbo.UpdateCustomer    @CustomerID   small update (used by the blocking test; fires an audit trigger)
Extra objects used by the deep-dive sections:
  dbo.CustomerReport  (slow for the big customer: the app times out, section D)
  dbo.CreditUsage     (divide by zero for some customers, section D)
  dbo.OrdersSorted    (sort + memory grant, sections D and H)
  dbo.CloseOldOrders  (big update: log bytes, section D)
  dbo.SearchOrders    (optional parameter, OPPO in 2025, section H)
  dbo.fn_CustomerOrderCount, dbo.trg_Customers_Audit (function and trigger, section C)

Query Store is turned on with DEMO settings: 1-minute intervals and capture mode ALL,
so every query shows up at once. B_Settings_And_Health.sql has the settings to use on a real server.
MAXDOP is 1 so plans are simple to read. Takes about 30-60 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('QueryStoreDemo') IS NOT NULL
BEGIN
    ALTER DATABASE QueryStoreDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE QueryStoreDemo;
END
GO

CREATE DATABASE QueryStoreDemo;
GO
ALTER DATABASE QueryStoreDemo SET RECOVERY SIMPLE;
GO

USE QueryStoreDemo;
GO

-- One thread keeps the plans simple to read
ALTER DATABASE SCOPED CONFIGURATION SET MAXDOP = 1;
GO

-- Newer versions can fix parameter sniffing on their own (PSP, 2022+) or learn from one run.
-- Turned off here so TEST 2 shows the classic plan regression. Section H turns them back on, one at a time.
DECLARE @setting sysname, @sql nvarchar(400);
DECLARE settings CURSOR LOCAL FAST_FORWARD FOR
    SELECT s FROM (VALUES ('PARAMETER_SENSITIVE_PLAN_OPTIMIZATION'),  -- 2022+
                          ('OPTIONAL_PARAMETER_OPTIMIZATION'),        -- 2025+
                          ('ROW_MODE_MEMORY_GRANT_FEEDBACK'),         -- 2019+
                          ('CE_FEEDBACK'),                            -- 2022+
                          ('DOP_FEEDBACK')                            -- 2022+
                   ) AS v(s);
OPEN settings;
FETCH NEXT FROM settings INTO @setting;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF EXISTS (SELECT 1 FROM sys.database_scoped_configurations WHERE name = @setting)
    BEGIN
        SET @sql = N'ALTER DATABASE SCOPED CONFIGURATION SET ' + @setting + N' = OFF;';
        EXEC (@sql);
    END
    FETCH NEXT FROM settings INTO @setting;
END
CLOSE settings; DEALLOCATE settings;
GO

CREATE TABLE dbo.Customers
(
    CustomerID   int          NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    CustomerName varchar(50)  NOT NULL,
    Country      varchar(30)  NOT NULL,
    CreditLimit  money        NOT NULL
);

CREATE TABLE dbo.Orders
(
    OrderID    int          NOT NULL IDENTITY(1,1) CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID int          NOT NULL,
    OrderDate  date         NOT NULL,
    Amount     decimal(10,2) NOT NULL,
    Status     varchar(10)  NOT NULL,
    Filler     char(200)    NOT NULL CONSTRAINT DF_Orders_Filler DEFAULT ('x')
);
GO

-- 40,001 customers
WITH n AS (SELECT TOP (40001) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
           FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b)
INSERT dbo.Customers (CustomerID, CustomerName, Country, CreditLimit)
SELECT i,
       CASE WHEN i = 1 THEN 'Big Reseller Ltd' ELSE CONCAT('Customer ', i) END,
       CHOOSE(i % 5 + 1, 'Canada', 'USA', 'UK', 'Germany', 'India'),
       1000 + (i % 50) * 100
FROM n;
GO

-- Customer 1: 200,000 orders
WITH n AS (SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
           FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b)
INSERT dbo.Orders WITH (TABLOCK) (CustomerID, OrderDate, Amount, Status)
SELECT 1,
       DATEADD(DAY, i % 1095, '20240101'),
       10 + (i % 500),
       CHOOSE(i % 4 + 1, 'New', 'Paid', 'Shipped', 'Closed')
FROM n;

-- Customers 2 to 40,001: 20 orders each (800,000 rows)
WITH n AS (SELECT TOP (800000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i
           FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b)
INSERT dbo.Orders WITH (TABLOCK) (CustomerID, OrderDate, Amount, Status)
SELECT 2 + i / 20,
       DATEADD(DAY, i % 1095, '20240101'),
       10 + (i % 500),
       CHOOSE(i % 4 + 1, 'New', 'Paid', 'Shipped', 'Closed')
FROM n;
GO

-- Customer 40,002: one order
INSERT dbo.Customers (CustomerID, CustomerName, Country, CreditLimit) VALUES (40002, 'Tiny Shop', 'UK', 500);
INSERT dbo.Orders (CustomerID, OrderDate, Amount, Status) VALUES (40002, '20250101', 10, 'New');
GO

-- Not covering on purpose: few rows = seek + lookup, many rows = scan
CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
GO

CREATE OR ALTER PROCEDURE dbo.GetCustomerOrders @CustomerID int
AS
SET NOCOUNT ON;
SELECT o.OrderID, o.OrderDate, o.Amount, o.Status
FROM dbo.Orders AS o
WHERE o.CustomerID = @CustomerID;
GO

CREATE OR ALTER PROCEDURE dbo.SalesByMonth @Year int
AS
SET NOCOUNT ON;
SELECT DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1) AS SalesMonth,
       c.Country,
       COUNT(*)      AS Orders,
       SUM(o.Amount) AS Sales
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.OrderDate >= DATEFROMPARTS(@Year, 1, 1)
  AND o.OrderDate <  DATEFROMPARTS(@Year + 1, 1, 1)
GROUP BY DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1), c.Country
ORDER BY SalesMonth, Sales DESC;
GO

CREATE OR ALTER PROCEDURE dbo.UpdateCustomer @CustomerID int
AS
SET NOCOUNT ON;
UPDATE dbo.Customers
SET CreditLimit = CreditLimit + 1
WHERE CustomerID = @CustomerID;
GO

-- ===== Extra objects for the deep-dive sections (C, D, E, G, H) =====

-- C3: a trigger writes to an audit table (trigger statements get the trigger's own object_id)
CREATE TABLE dbo.CustomerAudit
(
    AuditID    int IDENTITY(1,1) NOT NULL CONSTRAINT PK_CustomerAudit PRIMARY KEY,
    CustomerID int       NOT NULL,
    ChangedAt  datetime2 NOT NULL CONSTRAINT DF_CustomerAudit_ChangedAt DEFAULT (SYSDATETIME())
);
GO
CREATE OR ALTER TRIGGER dbo.trg_Customers_Audit ON dbo.Customers AFTER UPDATE
AS
SET NOCOUNT ON;
INSERT dbo.CustomerAudit (CustomerID) SELECT CustomerID FROM inserted;
GO

-- C3: a scalar function with its own query inside (INLINE = OFF on 2019+ so it stays a separate object)
DECLARE @inline nvarchar(30) = CASE WHEN CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 15
                                    THEN N' WITH INLINE = OFF' ELSE N'' END;
EXEC (N'CREATE OR ALTER FUNCTION dbo.fn_CustomerOrderCount (@CustomerID int) RETURNS int' + @inline + N'
AS
BEGIN
    RETURN (SELECT COUNT(*) FROM dbo.Orders WHERE CustomerID = @CustomerID);
END');
GO

-- D1: a report that is fast for normal customers and very slow for the big one (the app times out)
CREATE OR ALTER PROCEDURE dbo.CustomerReport @CustomerID int
AS
SET NOCOUNT ON;
SELECT COUNT_BIG(*) AS order_pairs
FROM dbo.Orders AS a
JOIN dbo.Orders AS b ON b.CustomerID = a.CustomerID AND b.OrderDate >= a.OrderDate
WHERE a.CustomerID = @CustomerID;
GO

-- D2: fails with divide by zero for customers whose credit limit is exactly 1000
CREATE OR ALTER PROCEDURE dbo.CreditUsage @CustomerID int
AS
SET NOCOUNT ON;
SELECT c.CustomerID, SUM(o.Amount) / (c.CreditLimit - 1000) AS usage_ratio
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = @CustomerID
GROUP BY c.CustomerID, c.CreditLimit;
GO

-- D4 / H5: sorts wide rows; the memory grant depends on the value it was compiled for
CREATE OR ALTER PROCEDURE dbo.OrdersSorted @CustomerID int
AS
SET NOCOUNT ON;
SELECT o.OrderID, o.OrderDate, o.Amount, o.Filler
FROM dbo.Orders AS o
WHERE o.CustomerID = @CustomerID
ORDER BY o.Filler, o.OrderDate;
GO

-- D4: a big update (log bytes)
CREATE OR ALTER PROCEDURE dbo.CloseOldOrders @Year int
AS
SET NOCOUNT ON;
UPDATE dbo.Orders
SET Status = CASE WHEN Status = 'Closed' THEN 'Paid' ELSE 'Closed' END
WHERE OrderDate >= DATEFROMPARTS(@Year, 1, 1) AND OrderDate < DATEFROMPARTS(@Year, 4, 1);
GO

-- H4 (2025 OPPO): optional parameter, "show one customer, or all when NULL"
CREATE OR ALTER PROCEDURE dbo.SearchOrders @CustomerID int = NULL
AS
SET NOCOUNT ON;
SELECT o.OrderID, o.CustomerID, o.OrderDate, o.Amount
FROM dbo.Orders AS o
WHERE (o.CustomerID = @CustomerID OR @CustomerID IS NULL);
GO

-- Query Store: DEMO settings (fast to see). See B_Settings_And_Health.sql for real-server settings.
ALTER DATABASE QueryStoreDemo SET QUERY_STORE = ON;
ALTER DATABASE QueryStoreDemo SET QUERY_STORE
(
    OPERATION_MODE              = READ_WRITE,
    QUERY_CAPTURE_MODE          = ALL,   -- demo only: real servers use AUTO (or CUSTOM, 2019+)
    INTERVAL_LENGTH_MINUTES     = 1,     -- demo only: real servers use 15 or 60
    DATA_FLUSH_INTERVAL_SECONDS = 60,
    MAX_STORAGE_SIZE_MB         = 500,
    SIZE_BASED_CLEANUP_MODE     = AUTO,
    MAX_PLANS_PER_QUERY         = 200,
    WAIT_STATS_CAPTURE_MODE     = ON     -- 2017+
);
GO

UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
UPDATE STATISTICS dbo.Customers WITH FULLSCAN;
GO
ALTER DATABASE QueryStoreDemo SET QUERY_STORE CLEAR;   -- start empty: only our workload
GO

SELECT (SELECT COUNT(*) FROM dbo.Customers)                     AS customers,
       (SELECT COUNT(*) FROM dbo.Orders)                        AS orders,
       (SELECT COUNT(*) FROM dbo.Orders WHERE CustomerID = 1)   AS big_customer_orders,
       (SELECT COUNT(*) FROM dbo.Orders WHERE CustomerID = 2)   AS normal_customer_orders,
       actual_state_desc AS query_store_state,
       query_capture_mode_desc,
       interval_length_minutes
FROM sys.database_query_store_options;
PRINT 'Expected: 40002 customers, 1000001 orders, 200000 for customer 1, 20 for customer 2, READ_WRITE, ALL, 1';
GO
