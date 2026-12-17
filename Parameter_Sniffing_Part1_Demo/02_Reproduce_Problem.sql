/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM: one cached plan, two very different customers.

Requires: 01_Setup_Database.sql has been run first.
Each call is followed by dbo.ShowLastCall: reads, time, and the value the plan was built for.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

-------------------------------------------------------------------------------------------
-- ROUND 1: the small customer runs first, so its value is "sniffed" into the plan.
-------------------------------------------------------------------------------------------

PRINT 'Customer 2 (3 orders) compiles the plan: expect an index seek + key lookup, about 12 reads.';
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;
GO

PRINT 'Customer 1 (700,000 orders) REUSES that plan: expect about 2.1 million logical reads.';
EXEC dbo.GetCustomerOrders @CustomerID = 1;
EXEC dbo.ShowLastCall;
GO

-------------------------------------------------------------------------------------------
-- ROUND 2: throw the plan away and let the big customer go first.
-------------------------------------------------------------------------------------------

EXEC sp_recompile N'dbo.GetCustomerOrders';   -- marks just this procedure for recompile
GO

PRINT 'Customer 1 compiles the plan now: expect a scan of the whole table.';
EXEC dbo.GetCustomerOrders @CustomerID = 1;
EXEC dbo.ShowLastCall;
GO

PRINT 'Customer 2 REUSES the scan plan: the whole table is read to find 3 rows.';
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;
GO
