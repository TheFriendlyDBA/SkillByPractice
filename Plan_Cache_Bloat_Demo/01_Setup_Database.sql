/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the PlanCacheDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database.

Data:
  dbo.Customers  20,000 customers.
  dbo.Orders     about 1,000,000 orders. Customer 1 is a big wholesale account with 200,000 orders.
                 Every other customer has 40 orders. (The big one matters in file 08.)
Index: one on Orders (CustomerID).

Two helper procedures, so the tests stay short:
  dbo.RunAppQueries  plays the application. It sends the same query many times, either with
                     the customer number typed into the text (literal), the same text every
                     time (same), or as a parameter (sp_executesql). It reports compilations,
                     CPU and elapsed time for the whole run.
  dbo.ShowPlanCache  shows what this database has in the plan cache: plans, single-use plans,
                     total uses and megabytes, plus three sample plans.
Takes about 15-30 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('PlanCacheDemo') IS NOT NULL
BEGIN
    ALTER DATABASE PlanCacheDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE PlanCacheDemo;
END
GO

CREATE DATABASE PlanCacheDemo;
GO
ALTER DATABASE PlanCacheDemo SET RECOVERY SIMPLE;
-- Query Store off, so the only plan storage we look at is the plan cache
ALTER DATABASE PlanCacheDemo SET QUERY_STORE = OFF;
GO

USE PlanCacheDemo;
GO

-- One thread keeps the plans simple to read
ALTER DATABASE SCOPED CONFIGURATION SET MAXDOP = 1;
-- SQL Server 2022+ can keep several plans for one parameterized query (PSP optimization).
-- Turned off so file 08 shows the classic behaviour: one plan for every value.
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 16
    EXEC (N'ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = OFF;');
GO

CREATE TABLE dbo.Customers
(
    CustomerID   int          NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    CustomerName varchar(60)  NOT NULL,
    City         varchar(40)  NOT NULL,
    CreditLimit  money        NOT NULL
);

CREATE TABLE dbo.Orders
(
    OrderID    int          NOT NULL IDENTITY CONSTRAINT PK_Orders PRIMARY KEY CLUSTERED,
    CustomerID int          NOT NULL,
    OrderDate  date         NOT NULL,
    Amount     money        NOT NULL,
    Filler     char(200)    NOT NULL DEFAULT ''   -- makes each row wide, like a real table
);
GO

-- 20,000 customers
WITH n AS
(
    SELECT TOP (20000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT dbo.Customers (CustomerID, CustomerName, City, CreditLimit)
SELECT i,
       CASE WHEN i = 1 THEN 'Big Wholesale Ltd' ELSE 'Customer ' + CAST(i AS varchar(10)) END,
       CHOOSE(i % 5 + 1, 'Toronto', 'Montreal', 'Vancouver', 'Calgary', 'Halifax'),
       1000 + i % 50 * 100
FROM n;
GO

-- 999,960 orders: customer 1 has 200,000, customers 2 to 20,000 have 40 each
WITH n AS
(
    SELECT TOP (999960) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT dbo.Orders WITH (TABLOCK) (CustomerID, OrderDate, Amount, Filler)
SELECT CASE WHEN i <= 200000 THEN 1 ELSE (i - 200001) % 19999 + 2 END,
       DATEADD(DAY, i % 1500, '2022-01-01'),
       10 + i % 990,
       'Order notes'
FROM n;
GO

CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
UPDATE STATISTICS dbo.Orders WITH FULLSCAN;
UPDATE STATISTICS dbo.Customers WITH FULLSCAN;
GO

-- Helper 1: plays the application
CREATE OR ALTER PROCEDURE dbo.RunAppQueries
    @Query nvarchar(max),          -- the app's query; @id marks the customer number
    @Calls int = 1000,             -- how many times the app sends it
    @Style varchar(20) = 'literal' -- literal | same | sp_executesql
AS
BEGIN
    SET NOCOUNT ON;
    SET STATISTICS XML OFF;
    -- The app reads the rows it gets back; here we just keep them in a temp table
    CREATE TABLE #rows (a sql_variant, b sql_variant, c sql_variant);

    DECLARE @i int = 1, @sql nvarchar(max), @id int;
    DECLARE @start datetime2 = SYSDATETIME();
    DECLARE @cpu int = (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID);
    DECLARE @comp bigint = (SELECT cntr_value FROM sys.dm_os_performance_counters
                            WHERE counter_name = 'SQL Compilations/sec' AND object_name LIKE '%SQL Statistics%');

    WHILE @i <= @Calls
    BEGIN
        SET @id = @i + 1;   -- customers 2, 3, 4 ... (the big customer 1 is left out)

        IF @Style = 'literal'          -- the number is typed into the query text
        BEGIN
            SET @sql = REPLACE(@Query, N'@id', CAST(@id AS nvarchar(10)));
            INSERT #rows EXEC (@sql);
        END
        ELSE IF @Style = 'same'        -- the very same text every time (customer 42)
        BEGIN
            SET @sql = REPLACE(@Query, N'@id', N'42');
            INSERT #rows EXEC (@sql);
        END
        ELSE                           -- sp_executesql: the number is a parameter
            INSERT #rows EXEC sys.sp_executesql @Query, N'@id int', @id = @id;

        SET @i += 1;
    END

    SELECT @Calls AS calls,
           @Style AS style,
           (SELECT cntr_value FROM sys.dm_os_performance_counters
            WHERE counter_name = 'SQL Compilations/sec' AND object_name LIKE '%SQL Statistics%') - @comp
               AS compilations,
           (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID) - @cpu AS cpu_ms,
           DATEDIFF(MILLISECOND, @start, SYSDATETIME()) AS elapsed_ms;
END
GO

-- Helper 2: what this database has in the plan cache
CREATE OR ALTER PROCEDURE dbo.ShowPlanCache
AS
BEGIN
    SET NOCOUNT ON;
    SET STATISTICS XML OFF;

    WITH p AS
    (
        SELECT cp.objtype, cp.cacheobjtype, cp.usecounts, cp.size_in_bytes, st.text
        FROM sys.dm_exec_cached_plans AS cp
        CROSS APPLY sys.dm_exec_sql_text(cp.plan_handle) AS st
        CROSS APPLY (SELECT CAST(value AS int) AS dbid
                     FROM sys.dm_exec_plan_attributes(cp.plan_handle)
                     WHERE attribute = 'dbid') AS pa
        WHERE pa.dbid = DB_ID('PlanCacheDemo')
          AND cp.objtype IN ('Adhoc', 'Prepared')
          AND st.text LIKE '%Customers%'
          AND st.text NOT LIKE '%RunAppQueries%'
          AND st.text NOT LIKE '%ShowPlanCache%'
          AND st.text NOT LIKE '%dm_exec%'
    )
    SELECT objtype,
           cacheobjtype,
           COUNT(*)                                            AS plans,
           SUM(CASE WHEN usecounts = 1 THEN 1 ELSE 0 END)      AS single_use,
           SUM(usecounts)                                      AS total_uses,
           CAST(SUM(CAST(size_in_bytes AS bigint)) / 1048576.0 AS decimal(10,2)) AS size_mb
    FROM p
    GROUP BY objtype, cacheobjtype
    ORDER BY objtype, cacheobjtype;

    -- three sample plans: look at the text and the use count
    SELECT TOP (3) objtype, cacheobjtype, usecounts, size_in_bytes / 1024 AS size_kb,
           LTRIM(REPLACE(REPLACE(LEFT(text, 150), CHAR(13), ' '), CHAR(10), ' ')) AS query_text
    FROM sys.dm_exec_cached_plans AS cp
    CROSS APPLY sys.dm_exec_sql_text(cp.plan_handle) AS st
    CROSS APPLY (SELECT CAST(value AS int) AS dbid
                 FROM sys.dm_exec_plan_attributes(cp.plan_handle)
                 WHERE attribute = 'dbid') AS pa
    WHERE pa.dbid = DB_ID('PlanCacheDemo')
      AND cp.objtype IN ('Adhoc', 'Prepared')
      AND st.text LIKE '%Customers%'
      AND st.text NOT LIKE '%RunAppQueries%'
      AND st.text NOT LIKE '%ShowPlanCache%'
      AND st.text NOT LIKE '%dm_exec%'
    ORDER BY cp.objtype DESC, cp.usecounts DESC;
END
GO

SELECT (SELECT COUNT(*) FROM dbo.Customers) AS Customers,
       (SELECT COUNT(*) FROM dbo.Orders)    AS Orders,
       (SELECT COUNT(*) FROM dbo.Orders WHERE CustomerID = 1)  AS BigCustomerOrders,
       (SELECT COUNT(*) FROM dbo.Orders WHERE CustomerID = 42) AS Customer42Orders;
GO

-- Start the demo with an empty plan cache for this database only
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
