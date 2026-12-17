/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the ParameterSniffingDemo database used by every file in
this folder. Run this once before any other file. Safe to re-run at any time -- it drops
and recreates the database, which also resets the whole demo to a clean state.

Lab/test server only. Tested on SQL Server 2025 (17.0), compatibility level 170.
Creates 1 million rows (~300 MB); takes well under a minute on a small VM.
*****************************************************************************************/

USE master;
GO

IF DB_ID('ParameterSniffingDemo') IS NOT NULL
BEGIN
    ALTER DATABASE ParameterSniffingDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ParameterSniffingDemo;
END
GO

CREATE DATABASE ParameterSniffingDemo;
GO
ALTER DATABASE ParameterSniffingDemo SET RECOVERY SIMPLE;
ALTER DATABASE ParameterSniffingDemo SET COMPATIBILITY_LEVEL = 170;
GO

-- Query Store records every plan and its runtime stats; 1-minute intervals suit a demo.
ALTER DATABASE ParameterSniffingDemo SET QUERY_STORE = ON
(
    OPERATION_MODE = READ_WRITE,
    QUERY_CAPTURE_MODE = ALL,
    INTERVAL_LENGTH_MINUTES = 1,
    DATA_FLUSH_INTERVAL_SECONDS = 60
);
GO

USE ParameterSniffingDemo;
GO

-- Compatibility level 160+ turns on Parameter Sensitive Plan (PSP) optimization, which
-- can hide the classic problem. Switch it OFF for now; 05_Fix_PSP.sql turns it back on.
ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = OFF;
GO

-------------------------------------------------------------------------------------------
-- Skewed data: customer 1 is a huge account (70% of all orders); the other 100,000
-- customers have 3 orders each. Skew like this is what parameter sniffing needs.
-------------------------------------------------------------------------------------------

CREATE TABLE dbo.Orders
(
    OrderID     INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID  INT           NOT NULL,
    OrderDate   DATETIME2(0)  NOT NULL,
    Amount      DECIMAL(10,2) NOT NULL,
    Notes       CHAR(200)     NOT NULL CONSTRAINT DF_Orders_Notes DEFAULT ('order notes')
);
GO

INSERT INTO dbo.Orders WITH (TABLOCK) (CustomerID, OrderDate, Amount)
SELECT
    CASE WHEN n % 10 < 7 THEN 1 ELSE 2 + (n / 10) % 100000 END,
    DATEADD(MINUTE, -n, '2026-12-01'),
    (n % 1000) + 0.99
FROM
(
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_columns a CROSS JOIN sys.all_columns b
) AS numbers;
GO

-- Narrow index: great for a few rows (seek + key lookup), terrible for 700,000 rows.
CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
GO

CREATE OR ALTER PROCEDURE dbo.GetCustomerOrders
    @CustomerID INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT COUNT(*)       AS OrderCount,
           SUM(Amount)    AS TotalAmount,
           MAX(OrderDate) AS LastOrderDate
    FROM dbo.Orders
    WHERE CustomerID = @CustomerID;
END;
GO

-- Demo helper (not part of the problem): prints the LAST call of GetCustomerOrders as one
-- line -- logical reads, elapsed time, and the value its cached plan was compiled for.
CREATE OR ALTER PROCEDURE dbo.ShowLastCall
AS
BEGIN
    SET NOCOUNT ON;
    SET STATISTICS XML OFF;   -- keep this helper out of the "Include Actual Execution Plan" tab
    DECLARE @reads BIGINT, @ms BIGINT, @compiled VARCHAR(20);
    DECLARE @no_value_note VARCHAR(50) =
        CASE WHEN EXISTS (SELECT 1 FROM sys.database_scoped_configurations
                          WHERE name = 'PARAMETER_SENSITIVE_PLAN_OPTIMIZATION' AND value = 1)
             THEN 'PSP picked a plan variant for this value'
             ELSE 'fresh plan for this call (RECOMPILE)' END;

    SELECT TOP (1)
        @reads    = ps.last_logical_reads,
        @ms       = ps.last_elapsed_time / 1000,
        @compiled = qp.query_plan.value('declare namespace p="http://schemas.microsoft.com/sqlserver/2004/07/showplan";
                    (//p:ParameterList/p:ColumnReference/@ParameterCompiledValue)[1]', 'varchar(20)')
    FROM sys.dm_exec_procedure_stats AS ps
    CROSS APPLY sys.dm_exec_query_plan(ps.plan_handle) AS qp
    WHERE ps.database_id = DB_ID()
      AND ps.object_id = OBJECT_ID('dbo.GetCustomerOrders')
    ORDER BY ps.last_execution_time DESC;

    PRINT CONCAT('    >>> ', FORMAT(@reads, 'N0'), ' logical reads | ', FORMAT(@ms, 'N0'),
                 ' ms | ', ISNULL('plan compiled for @CustomerID = ' + REPLACE(REPLACE(@compiled, '(', ''), ')', ''),
                 @no_value_note));
END;
GO

-- Quick check of the skew: expect 700,000 orders for customer 1 and 3 for customer 2.
SELECT CustomerID, COUNT(*) AS Orders
FROM dbo.Orders
WHERE CustomerID IN (1, 2)
GROUP BY CustomerID;
GO
