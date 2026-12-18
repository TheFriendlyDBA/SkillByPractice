/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the ShippingDemo database used by every file in this
folder. Run it once before anything else. Safe to re-run: it drops and recreates the
database, which also resets the plan cache entries and Query Store for this demo.

The database keeps the instance's default compatibility level, so on SQL Server 2022
and 2025 the Parameter Sensitive Plan (PSP) optimization stays ON. That is on purpose:
the version check at the end of the video shows whether PSP hides the problem.

Creates 400,000 rows (about 100 MB). Takes a few seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('ShippingDemo') IS NOT NULL
BEGIN
    ALTER DATABASE ShippingDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ShippingDemo;
END
GO

CREATE DATABASE ShippingDemo;
GO
ALTER DATABASE ShippingDemo SET RECOVERY SIMPLE;
GO

-- Query Store is OFF by default on SQL Server 2019, so turn it on for every version.
-- One-minute intervals make the data show up quickly in the Query Store reports.
ALTER DATABASE ShippingDemo SET QUERY_STORE = ON
(
    OPERATION_MODE = READ_WRITE,
    QUERY_CAPTURE_MODE = ALL,
    INTERVAL_LENGTH_MINUTES = 1,
    DATA_FLUSH_INTERVAL_SECONDS = 60
);
GO

USE ShippingDemo;
GO

-------------------------------------------------------------------------------------------
-- Skewed data: carrier 1 is the big national carrier with 300,000 shipments.
-- Carriers 2 to 201 are small local carriers with 500 shipments each.
-------------------------------------------------------------------------------------------

CREATE TABLE dbo.Shipments
(
    ShipmentID        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Shipments PRIMARY KEY CLUSTERED,
    CarrierID         INT           NOT NULL,
    ShipDate          DATE          NOT NULL,
    DestinationState  CHAR(2)       NOT NULL,
    ShippingCost      DECIMAL(9,2)  NOT NULL,
    TrackingNotes     CHAR(200)     NOT NULL CONSTRAINT DF_Shipments_TrackingNotes DEFAULT ('in transit')
);
GO

WITH Numbers AS
(
    SELECT TOP (400000)
           ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects AS a
    CROSS JOIN sys.all_objects AS b
    CROSS JOIN sys.all_objects AS c
)
INSERT INTO dbo.Shipments (CarrierID, ShipDate, DestinationState, ShippingCost)
SELECT CASE WHEN n <= 100000 THEN 2 + (n % 200) ELSE 1 END,
       DATEADD(DAY, -CAST(n % 730 AS INT), CAST('2026-12-01' AS DATE)),
       CHOOSE(CAST(n % 20 AS INT) + 1,
              'CA','TX','NY','FL','IL','PA','OH','GA','NC','MI',
              'NJ','VA','WA','AZ','MA','TN','IN','MO','MD','WI'),
       CAST(5 + (n % 5000) / 100.0 AS DECIMAL(9,2))
FROM Numbers;
GO

-- Not covering: a seek on this index needs a Key Lookup for the other columns.
CREATE INDEX IX_Shipments_CarrierID ON dbo.Shipments (CarrierID);
GO

-------------------------------------------------------------------------------------------
-- The report the app calls: shipments per state for one carrier.
-------------------------------------------------------------------------------------------

CREATE PROCEDURE dbo.usp_GetShipmentsByCarrier
    @CarrierID INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.DestinationState,
           COUNT(*)            AS Shipments,
           SUM(s.ShippingCost) AS TotalCost,
           MAX(s.ShipDate)     AS LastShipDate
    FROM dbo.Shipments AS s
    WHERE s.CarrierID = @CarrierID
    GROUP BY s.DestinationState
    ORDER BY s.DestinationState;
END
GO

-- Quick check: 1 big carrier, 200 small ones.
SELECT CASE WHEN CarrierID = 1 THEN 'Carrier 1 (big)' ELSE 'Carriers 2-201 (small)' END AS CarrierGroup,
       COUNT(DISTINCT CarrierID) AS Carriers,
       COUNT(*)                  AS Shipments
FROM dbo.Shipments
GROUP BY CASE WHEN CarrierID = 1 THEN 'Carrier 1 (big)' ELSE 'Carriers 2-201 (small)' END;
GO

-- Start Query Store clean, so the data load above doesn't show up in its reports.
ALTER DATABASE ShippingDemo SET QUERY_STORE CLEAR;
GO
