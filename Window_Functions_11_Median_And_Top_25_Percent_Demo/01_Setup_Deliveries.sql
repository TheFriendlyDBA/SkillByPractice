/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: adds dbo.Deliveries to the SalesLab database. Run Video 1's setup first: it creates SalesLab.
Safe to re-run: it drops and recreates only dbo.Deliveries. Works on SQL Server 2017 and later.
One row per order, 20,000,000 rows, 200 stores, the same rows on every server.
DeliveryMinutes is uneven, like real life: most orders arrive fast, a few take weeks.
Small PC? Change @Rows below to 2000000.
It also creates dbo.DeliveriesSmall: the first 1,000,000 deliveries, for the side points.
There, CustomerID splits them into 50,000 small groups of 20 deliveries each.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.Deliveries;
GO
CREATE TABLE dbo.Deliveries
(
    OrderID         int      NOT NULL CONSTRAINT PK_Deliveries PRIMARY KEY CLUSTERED,
    StoreID         int      NOT NULL,
    DeliveryMinutes int      NOT NULL,
    Carrier         char(20) NOT NULL
);
GO

DECLARE @Rows int = 20000000;              -- 2000000 on a small PC

WITH n AS
(
    SELECT TOP (@Rows) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_columns a CROSS JOIN sys.all_columns b CROSS JOIN sys.all_columns c
),
spread AS      -- a fixed formula that looks random: a number from 0 to 1 for each order
(
    SELECT i,
           CAST((i * 630360016) % 2147483647 % 200 AS int) + 1 AS StoreID,
           ((i * 1220703125) % 2147483647) / 2147483647.0E0    AS u
    FROM n
)
INSERT dbo.Deliveries WITH (TABLOCK) (OrderID, StoreID, DeliveryMinutes, Carrier)
SELECT i, StoreID,
       CAST((120 + 1800 * u + 40000 * POWER(u, 20)) * (0.8E0 + StoreID % 5 * 0.1E0) AS int),
       CONCAT('Carrier ', i % 7 + 1)
FROM spread
OPTION (RECOMPILE);
GO
UPDATE STATISTICS dbo.Deliveries WITH FULLSCAN;
GO

DROP TABLE IF EXISTS dbo.DeliveriesSmall;
GO
CREATE TABLE dbo.DeliveriesSmall
(
    OrderID         int      NOT NULL CONSTRAINT PK_DeliveriesSmall PRIMARY KEY CLUSTERED,
    StoreID         int      NOT NULL,
    CustomerID      int      NOT NULL,
    DeliveryMinutes int      NOT NULL,
    Carrier         char(20) NOT NULL
);
INSERT dbo.DeliveriesSmall WITH (TABLOCK) (OrderID, StoreID, CustomerID, DeliveryMinutes, Carrier)
SELECT OrderID, StoreID, OrderID % 50000 + 1, DeliveryMinutes, Carrier
FROM dbo.Deliveries
WHERE OrderID <= 1000000;
CREATE INDEX IX_DeliveriesSmall_Customer_Minutes ON dbo.DeliveriesSmall (CustomerID, DeliveryMinutes);
UPDATE STATISTICS dbo.DeliveriesSmall WITH FULLSCAN;
GO

-- What we built
SELECT COUNT(*) AS Deliveries, COUNT(DISTINCT StoreID) AS Stores,
       MIN(DeliveryMinutes) AS Fastest, MAX(DeliveryMinutes) AS Slowest
FROM dbo.Deliveries;
GO
