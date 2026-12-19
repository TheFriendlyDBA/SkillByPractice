/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the OrderPickDemo database used by every file in this
folder. Run it on each instance you want to compare (SQL Server 2017, 2019, 2022, 2025).
Safe to re-run: it drops and recreates the database.

The database keeps the instance's default compatibility level:
  2017 = 140 (table variables are always guessed at 1 row)
  2019 = 150, 2022 = 160, 2025 = 170 (table variable deferred compilation is ON)

Data:
  dbo.Orders      500,000 orders. 50,000 of them are not shipped yet and are late.
                  Only 10 of the late orders are 60 or more days late.
  dbo.OrderLines  about 3,000,000 lines (6 per order), with a non-covering index on OrderID.
Takes about 20-30 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('OrderPickDemo') IS NOT NULL
BEGIN
    ALTER DATABASE OrderPickDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE OrderPickDemo;
END
GO

CREATE DATABASE OrderPickDemo;
GO
ALTER DATABASE OrderPickDemo SET RECOVERY SIMPLE;
GO
-- Query Store is not on by default before SQL Server 2022, so turn it on everywhere.
ALTER DATABASE OrderPickDemo SET QUERY_STORE = ON
(
    OPERATION_MODE = READ_WRITE,
    QUERY_CAPTURE_MODE = ALL,
    INTERVAL_LENGTH_MINUTES = 1,
    DATA_FLUSH_INTERVAL_SECONDS = 60
);
GO

USE OrderPickDemo;
GO

CREATE TABLE dbo.Orders
(
    OrderID     int     NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID  int     NOT NULL,
    OrderDate   date    NOT NULL,
    DueDate     date    NOT NULL,
    ShippedDate date    NULL
);

CREATE TABLE dbo.OrderLines
(
    OrderLineID int           NOT NULL CONSTRAINT PK_OrderLines PRIMARY KEY CLUSTERED,
    OrderID     int           NOT NULL,
    ProductID   int           NOT NULL,
    Quantity    int           NOT NULL,
    UnitPrice   decimal(10,2) NOT NULL,
    PickNotes   char(100)     NOT NULL
);
GO

-- 500,000 orders. Every 10th order is not shipped and is 1 to 50 days late
-- (as of 2026-12-01). Ten of them are 90 days late.
WITH n AS
(
    SELECT TOP (500000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b
)
INSERT dbo.Orders WITH (TABLOCK) (OrderID, CustomerID, OrderDate, DueDate, ShippedDate)
SELECT  i,
        1 + i % 20000,
        DATEADD(DAY, -(i % 365), '2026-11-30'),
        CASE WHEN i % 10 <> 0       THEN DATEADD(DAY, 7, DATEADD(DAY, -(i % 365), '2026-11-30'))
             WHEN i % 50000 = 0     THEN DATEADD(DAY, -90, '2026-12-01')            -- 10 very late orders
             ELSE DATEADD(DAY, -(1 + (i / 10) % 50), '2026-12-01')                  -- 1 to 50 days late
        END,
        CASE WHEN i % 10 <> 0 THEN DATEADD(DAY, 3, DATEADD(DAY, -(i % 365), '2026-11-30')) END
FROM n;
GO

-- 6 lines per order: 3,000,000 lines.
WITH n AS
(
    SELECT TOP (3000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b
)
INSERT dbo.OrderLines WITH (TABLOCK) (OrderLineID, OrderID, ProductID, Quantity, UnitPrice, PickNotes)
SELECT  i,
        1 + (i - 1) / 6,
        1 + i % 500,
        1 + i % 9,
        5 + (i % 200) * 0.25,
        'Aisle ' + CAST(i % 40 AS varchar(10)) + ', bin ' + CAST(i % 300 AS varchar(10))
FROM n;
GO

-- Not covering on purpose: a plan that seeks here must look up the other columns.
CREATE INDEX IX_OrderLines_OrderID ON dbo.OrderLines (OrderID);
CREATE INDEX IX_Orders_ShippedDate_DueDate ON dbo.Orders (ShippedDate, DueDate);
GO

/* The report procedure: puts the late orders in a table variable, then totals
   their order lines per product. */
CREATE OR ALTER PROCEDURE dbo.usp_LateOrdersReport
    @MinDaysLate int
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @LateOrders TABLE (OrderID int NOT NULL PRIMARY KEY);

    INSERT @LateOrders (OrderID)
    SELECT o.OrderID
    FROM dbo.Orders AS o
    WHERE o.ShippedDate IS NULL
      AND o.DueDate <= DATEADD(DAY, -@MinDaysLate, '2026-12-01');

    SELECT  ol.ProductID,
            COUNT(*)                        AS LateLines,
            SUM(ol.Quantity)                AS Units,
            SUM(ol.Quantity * ol.UnitPrice) AS LateValue,
            MAX(ol.PickNotes)               AS LastPickNote
    FROM @LateOrders AS lo
    JOIN dbo.OrderLines AS ol
      ON ol.OrderID = lo.OrderID
    GROUP BY ol.ProductID
    ORDER BY ol.ProductID;
END
GO

-- Check: version, compatibility level, and how many orders are late.
SELECT  @@SERVERNAME                                  AS server_name,
        SERVERPROPERTY('ProductVersion')              AS build,
        (SELECT compatibility_level FROM sys.databases WHERE name = 'OrderPickDemo') AS compat_level,
        (SELECT COUNT(*) FROM dbo.Orders WHERE ShippedDate IS NULL)                    AS late_orders,
        (SELECT COUNT(*) FROM dbo.Orders WHERE ShippedDate IS NULL
                                           AND DueDate <= DATEADD(DAY, -60, '2026-12-01')) AS very_late_orders,
        (SELECT COUNT(*) FROM dbo.OrderLines)                                          AS order_lines;
GO

-- Start Query Store empty, so its reports show only the demo queries, not the data load.
ALTER DATABASE OrderPickDemo SET QUERY_STORE CLEAR;
GO
