/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the same report on SQL Server 2019, 2022 and 2025.

From SQL Server 2019 (compatibility level 150 and higher) a table variable's statement
is compiled when it first runs, after the table variable is filled. This is called
"table variable deferred compilation". The optimizer now sees 50,000 rows.

What changes in the plan: Estimated 50,000 = Actual 50,000, Hash Match joins instead
of 300,000 key lookups, no spill warning. Compare the reads and time with TEST 1.

Requires: 01_Setup_Database.sql on a SQL Server 2019, 2022 or 2025 instance.
Run it on each one. Keep the actual plan on (Ctrl+M).
*****************************************************************************************/

USE OrderPickDemo;
GO

SELECT  @@SERVERNAME AS server_name,
        compatibility_level
FROM sys.databases
WHERE name = 'OrderPickDemo';
GO

SET STATISTICS IO, TIME ON;
GO

EXEC dbo.usp_LateOrdersReport @MinDaysLate = 1;     -- 50,000 late orders
GO

SET STATISTICS IO, TIME OFF;
GO
