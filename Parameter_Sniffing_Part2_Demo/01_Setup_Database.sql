/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PART 2 SETUP: recreates the ParameterSniffingDemo database (same name as Part 1) with a
10-million-row SalesData table. Safe to re-run: it drops and recreates the database.

Lab/test server only. Tested on SQL Server 2017 (14.0). The fixes in this folder work on
SQL Server 2008 and later. On SQL Server 2022+ (compatibility level 160+), Parameter
Sensitive Plan (PSP) optimization can hide the problem, so this script switches it OFF
there (see Part 1 for PSP). Load takes about a minute; the database grows to ~3 GB.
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
ALTER DATABASE ParameterSniffingDemo MODIFY FILE (NAME = ParameterSniffingDemo, SIZE = 4GB);
ALTER DATABASE ParameterSniffingDemo MODIFY FILE (NAME = ParameterSniffingDemo_log, SIZE = 1GB);
GO

USE ParameterSniffingDemo;
GO

-- SQL Server 2022+ only: switch PSP off so the classic problem shows (no-op on 2017/2019).
IF EXISTS (SELECT 1 FROM sys.database_scoped_configurations
           WHERE name = 'PARAMETER_SENSITIVE_PLAN_OPTIMIZATION')
    EXEC (N'ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = OFF');
GO

-------------------------------------------------------------------------------------------
-- Skewed sales: region 1 is the giant (99% of all rows, 9.9 million). The other 1,000
-- regions have 100 sales each. Notes is a wide column, like most real tables have.
-------------------------------------------------------------------------------------------

CREATE TABLE dbo.SalesData
(
    SalesID         INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SalesData PRIMARY KEY CLUSTERED,
    RegionID        INT           NOT NULL,
    SalesAmount     DECIMAL(10,2) NOT NULL,
    SaleDate        DATE          NOT NULL,
    ProductCategory VARCHAR(50)   NOT NULL,
    Notes           CHAR(200)     NOT NULL CONSTRAINT DF_SalesData_Notes DEFAULT ('sales notes')
);
GO

INSERT INTO dbo.SalesData WITH (TABLOCK) (RegionID, SalesAmount, SaleDate, ProductCategory)
SELECT
    CASE WHEN n % 100 = 0 THEN 2 + (n / 100) % 1000 ELSE 1 END,
    (n * 37 + n / 100) % 10000 + 0.99,
    DATEADD(DAY, -(n % 365), '2026-12-31'),
    CASE WHEN (n / 7) % 10 = 0 THEN 'Electronics' ELSE 'Clothing' END
FROM
(
    SELECT TOP (10000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_columns a CROSS JOIN sys.all_columns b
) AS numbers;
GO

-- Narrow index: perfect for 100 rows (seek + key lookup), terrible for 9.9 million.
CREATE INDEX IX_RegionID ON dbo.SalesData (RegionID);
GO

CREATE OR ALTER PROCEDURE dbo.GetSalesByRegion
    @RegionID INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT ProductCategory,
           COUNT(*)         AS SalesCount,
           SUM(SalesAmount) AS TotalSales,
           AVG(SalesAmount) AS AverageSale
    FROM dbo.SalesData
    WHERE RegionID = @RegionID
    GROUP BY ProductCategory;
END;
GO

-- Demo helper (not part of the problem): prints the LAST call of GetSalesByRegion as one
-- line -- logical reads, elapsed time, the plan shape, its row estimate, and what it was
-- built for. Lines start with >>> : that's what to watch in every result.
CREATE OR ALTER PROCEDURE dbo.ShowLastCall
AS
BEGIN
    SET NOCOUNT ON;
    SET STATISTICS XML OFF;   -- keep this helper out of the "Include Actual Execution Plan" tab
    DECLARE @reads BIGINT, @ms BIGINT, @plan XML, @compiled VARCHAR(20), @est FLOAT,
            @shape VARCHAR(30), @built VARCHAR(80), @def NVARCHAR(MAX) = OBJECT_DEFINITION(OBJECT_ID('dbo.GetSalesByRegion'));

    SELECT TOP (1) @reads = ps.last_logical_reads, @ms = ps.last_elapsed_time / 1000, @plan = qp.query_plan
    FROM sys.dm_exec_procedure_stats AS ps
    CROSS APPLY sys.dm_exec_query_plan(ps.plan_handle) AS qp
    WHERE ps.database_id = DB_ID() AND ps.object_id = OBJECT_ID('dbo.GetSalesByRegion')
    ORDER BY ps.last_execution_time DESC;

    WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
    SELECT @compiled = @plan.value('(//ParameterList/ColumnReference/@ParameterCompiledValue)[1]', 'varchar(20)'),
           @est      = @plan.value('(//RelOp[@PhysicalOp="Index Seek" or @PhysicalOp="Clustered Index Scan"]/@EstimateRows)[1]', 'float'),
           @shape    = CASE WHEN @plan.exist('//IndexScan[@Lookup=1]') = 1 THEN 'Seek + Key Lookup'
                            WHEN @plan.exist('//RelOp[@PhysicalOp="Clustered Index Scan"]') = 1 THEN 'Clustered Index Scan' END;

    SET @built = CASE WHEN @def LIKE '%OPTION (RECOMPILE)%' THEN 'a fresh plan for every call (RECOMPILE)'
                      WHEN @def LIKE '%UNKNOWN%'            THEN 'the average region (OPTIMIZE FOR UNKNOWN)'
                      WHEN @def LIKE '%@LocalRegionID%'     THEN 'the average region (local variable)'
                      ELSE 'RegionID = ' + REPLACE(REPLACE(@compiled, '(', ''), ')', '') END;

    PRINT CONCAT('    >>> ', FORMAT(@reads, 'N0'), ' logical reads | ', FORMAT(@ms, 'N0'), ' ms | ',
                 ISNULL(@shape, 'plan not cached'), ', estimated ', FORMAT(@est, 'N0'), ' rows | built for ', @built);
END;
GO

-- Quick check of the skew: expect 9,900,000 sales for region 1 and 100 for region 2.
SELECT RegionID, COUNT(*) AS Sales
FROM dbo.SalesData
WHERE RegionID IN (1, 2)
GROUP BY RegionID;
GO
