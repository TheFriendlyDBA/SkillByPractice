/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Creates database TimeoutDemo: one very big customer, a slow report, and Query Store.
Works on SQL Server 2017 and later.
*****************************************************************************************/
USE master;
GO
CREATE DATABASE TimeoutDemo;
GO
ALTER DATABASE TimeoutDemo SET RECOVERY SIMPLE;
ALTER DATABASE TimeoutDemo SET QUERY_STORE = ON
      (OPERATION_MODE = READ_WRITE, QUERY_CAPTURE_MODE = ALL, INTERVAL_LENGTH_MINUTES = 1);
GO
USE TimeoutDemo;
GO
CREATE TABLE dbo.Customers (CustomerID int NOT NULL PRIMARY KEY, CustomerName varchar(50) NOT NULL, Balance money NOT NULL);
CREATE TABLE dbo.Orders (OrderID int IDENTITY PRIMARY KEY, CustomerID int NOT NULL, Amount money NOT NULL);
CREATE TABLE dbo.AppLog (LogID int IDENTITY PRIMARY KEY, LoggedAt datetime2(0) NOT NULL DEFAULT SYSDATETIME(),
                         Test varchar(10) NOT NULL, AppCall varchar(60) NOT NULL, Waited_ms int NOT NULL,
                         ErrorNumber int NULL, ErrorText varchar(200) NULL);
GO
INSERT dbo.Customers
SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), 'Customer', 100 FROM sys.all_columns;

-- 135,000 orders: customer 1 has 35,000 of them, the other 999 customers about 100 each
INSERT dbo.Orders (CustomerID, Amount)
SELECT CASE WHEN n <= 35000 THEN 1 ELSE 2 + n % 999 END, n * 37 % 100003
FROM (SELECT TOP (135000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
      FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b) AS x;

CREATE INDEX IX_Orders_Customer ON dbo.Orders (CustomerID) INCLUDE (Amount);
GO
-- The report: the 10 biggest orders of one customer, with their rank
CREATE PROCEDURE dbo.CustomerReport @CustomerID int AS
SELECT TOP (10) o.OrderID, o.Amount,
       (SELECT COUNT(*) FROM dbo.Orders AS b
        WHERE b.CustomerID = o.CustomerID AND b.Amount > o.Amount) + 1 AS AmountRank
FROM dbo.Orders AS o
WHERE o.CustomerID = @CustomerID
ORDER BY AmountRank, o.OrderID
OPTION (MAXDOP 1);
GO
CREATE PROCEDURE dbo.AddPayment @CustomerID int, @Amount money AS
UPDATE dbo.Customers SET Balance = Balance - @Amount WHERE CustomerID = @CustomerID;
GO
