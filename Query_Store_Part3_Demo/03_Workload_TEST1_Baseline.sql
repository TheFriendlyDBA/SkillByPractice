/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WORKLOAD - TEST 1: a normal day.
Runs about 2 minutes (two of the 1-minute Query Store intervals set in 01) and calls:
  - dbo.GetCustomerOrders for random normal customers (20 rows each), many times
  - dbo.GetCustomerOrders for the big customer (200,000 rows) now and then: same query, very
    different work -> shows up in "Queries With High Variation"
  - dbo.SalesByMonth every 50 calls: the heaviest query -> "Top Resource Consuming Queries"
  - an ad-hoc query with the OrderID typed in as a literal (not parameterized): every call is a
    NEW query in Query Store with the same query_hash -> see C_Find_Things.sql (same query_hash, many query_ids)
SSMS first: Query > Query Options > Results > Grid > tick "Discard results after execution"
(hundreds of result sets otherwise). Untick it again when the workload is done.
Requires 01_Setup_Database.sql.
*****************************************************************************************/

USE QueryStoreDemo;
GO
SET NOCOUNT ON;

DECLARE @i int = 1, @cust int, @order int, @sql nvarchar(400),
        @end datetime2 = DATEADD(SECOND, 120, SYSDATETIME());

EXEC dbo.GetCustomerOrders @CustomerID = 2;    -- first call: a normal customer, so the cached plan is seek + lookup

WHILE SYSDATETIME() < @end AND @i <= 20000    -- bounded: stops after 2 minutes or 20,000 loops
BEGIN
    SET @cust = 2 + ABS(CHECKSUM(NEWID())) % 40000;
    EXEC dbo.GetCustomerOrders @CustomerID = @cust;

    IF @i % 1000 = 0
        EXEC dbo.GetCustomerOrders @CustomerID = 1;     -- the big customer, now and then

    IF @i % 200 = 0
        EXEC dbo.SalesByMonth @Year = 2025;

    IF @i % 20 = 0
    BEGIN   -- ad-hoc, literal value: a new query text every time
        SET @order = 1 + ABS(CHECKSUM(NEWID())) % 1000000;
        SET @sql = N'SELECT c.CustomerName, o.Amount FROM dbo.Orders AS o JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID WHERE o.OrderID = '
                 + CAST(@order AS nvarchar(10)) + N';';
        EXEC (@sql);
    END

    SET @i += 1;
    WAITFOR DELAY '00:00:00.010';
END

PRINT CONCAT('TEST 1 done: ', @i - 1, ' loops.');
GO
