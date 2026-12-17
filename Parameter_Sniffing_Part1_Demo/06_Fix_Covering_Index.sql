/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX D (root cause): make one plan good for EVERY value.
The seek plan was only bad because of 700,000 key lookups into the table. If the index
already carries the columns the query needs, there is nothing to look up, so the seek is
cheap for 3 rows AND for 700,000 rows -- and it no longer matters which value is sniffed.

Requires: 01-05 have been run. Trade-off: a slightly bigger index to maintain on writes.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

CREATE INDEX IX_Orders_CustomerID_Covering
    ON dbo.Orders (CustomerID)
    INCLUDE (Amount, OrderDate);
GO

-- Same trap as before: small customer compiles first.
EXEC sp_recompile N'dbo.GetCustomerOrders';
GO
PRINT 'Covering index, small customer first: expect a seek with only a handful of reads.';
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;
PRINT 'Big customer reuses the same plan -- and it is fast now (no key lookups).';
EXEC dbo.GetCustomerOrders @CustomerID = 1;
EXEC dbo.ShowLastCall;
PRINT 'Same call again, now that the index pages are in memory:';
EXEC dbo.GetCustomerOrders @CustomerID = 1;
EXEC dbo.ShowLastCall;
GO
