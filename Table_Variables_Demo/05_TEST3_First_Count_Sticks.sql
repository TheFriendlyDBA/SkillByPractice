/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: on SQL Server 2019 and later, the FIRST row count sticks.

Deferred compilation builds the plan from the row count of the first run, and the
cached plan is reused after that. If the first call loads 10 rows, the plan is built
for 10 rows, and the next call with 50,000 rows gets the same slow plan as 2017.
It is parameter sniffing, for table variables.

SYMPTOMS: the same red flags as TEST 1, but the estimate is 10 instead of 1:
Estimated 10, Actual 50,000, Key Lookup 300,000 times, spill warning on the Sort.

Requires: 01_Setup_Database.sql on SQL Server 2019, 2022 or 2025.
STEP 1 runs without the actual plan. Turn it on (Ctrl+M) before STEP 2.
*****************************************************************************************/

USE OrderPickDemo;
GO

-- STEP 1: start clean, then the first call of the day: only 10 orders are 60+ days late.
EXEC sp_recompile 'dbo.usp_LateOrdersReport';
EXEC dbo.usp_LateOrdersReport @MinDaysLate = 60;
GO

-- STEP 2: the next call has 50,000 late orders, and reuses the plan built for 10.
SET STATISTICS IO, TIME ON;
EXEC dbo.usp_LateOrdersReport @MinDaysLate = 1;
SET STATISTICS IO, TIME OFF;
GO
