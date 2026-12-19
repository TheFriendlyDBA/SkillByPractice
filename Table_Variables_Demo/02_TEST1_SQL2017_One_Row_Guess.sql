/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: the report on SQL Server 2017 (compatibility level 140).

PROBLEM: the report puts 50,000 late orders in a table variable, then joins them to
3 million order lines. On SQL Server 2017 the optimizer always guesses that a table
variable holds 1 row.

SYMPTOMS to look for:
  - Messages tab: about a million logical reads on OrderLines (scan count 50,000),
    a Worktable, and many seconds of CPU.
  - Execution plan: Estimated 1 row, Actual 50,000 rows on the table variable scan,
    Nested Loops + Key Lookup run 300,000 times, a yellow warning on the Sort
    (it spilled to tempdb because the memory grant was sized for 1 row).

Requires: 01_Setup_Database.sql on a SQL Server 2017 instance.
Turn on the actual plan first: Query > Include Actual Execution Plan (Ctrl+M).
*****************************************************************************************/

USE OrderPickDemo;
GO

SET STATISTICS IO, TIME ON;
GO

EXEC dbo.usp_LateOrdersReport @MinDaysLate = 1;     -- 50,000 late orders
GO

SET STATISTICS IO, TIME OFF;
GO
