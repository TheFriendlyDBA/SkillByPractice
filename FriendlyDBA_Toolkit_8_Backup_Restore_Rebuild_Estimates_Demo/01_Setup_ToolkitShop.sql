/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: the ToolkitShop demo database, a small online shop. Start-ShopLoad.ps1 runs many app-like
sessions against it so the FriendlyDBA Toolkit demos show a problem session among normal traffic.
Works on SQL Server 2017 and higher. Re-running it drops and rebuilds the database.
  Customers 20,000 | Products 500 | Orders 200,000 | OrderLines about 600,000
  OrderHistory 4,000,000 rows, about 3 GB. Needs about 25 GB of free disk space with the backup and the copy.
*****************************************************************************************/
USE master;
GO
IF DB_ID(N'ToolkitShop') IS NOT NULL
BEGIN
    ALTER DATABASE ToolkitShop SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ToolkitShop;
END
GO
CREATE DATABASE ToolkitShop;
GO
ALTER DATABASE ToolkitShop SET RECOVERY SIMPLE;
GO
USE ToolkitShop;
GO
CREATE TABLE dbo.Customers (
    CustomerId int IDENTITY(1,1) PRIMARY KEY,
    Name       nvarchar(100) NOT NULL,
    City       nvarchar(50)  NOT NULL,
    CreatedAt  datetime2(0)  NOT NULL);

CREATE TABLE dbo.Products (
    ProductId int PRIMARY KEY,
    Name      nvarchar(100) NOT NULL,
    Price     decimal(10,2) NOT NULL,
    Stock     int           NOT NULL);

CREATE TABLE dbo.Orders (
    OrderId    int IDENTITY(1,1) PRIMARY KEY,
    CustomerId int           NOT NULL,
    OrderDate  datetime2(0)  NOT NULL,
    Status     tinyint       NOT NULL,   -- 1 new, 2 paid, 3 shipped
    Total      decimal(12,2) NOT NULL);
CREATE INDEX IX_Orders_Customer ON dbo.Orders (CustomerId, OrderDate);
CREATE INDEX IX_Orders_Date     ON dbo.Orders (OrderDate) INCLUDE (Total, Status);

CREATE TABLE dbo.OrderLines (
    OrderId   int           NOT NULL,
    LineNumber    int           NOT NULL,
    ProductId int           NOT NULL,
    Qty       int           NOT NULL,
    Price     decimal(10,2) NOT NULL,
    CONSTRAINT PK_OrderLines PRIMARY KEY (OrderId, LineNumber));
CREATE INDEX IX_OrderLines_Product ON dbo.OrderLines (ProductId) INCLUDE (Qty, Price);
GO
-- Numbers 1..200,000 without GENERATE_SERIES (2017 has none)
SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
INTO #n FROM sys.all_objects a CROSS JOIN sys.all_objects b;

INSERT dbo.Customers (Name, City, CreatedAt)
SELECT CONCAT(N'Customer ', n),
       CHOOSE(n % 8 + 1, N'London', N'Leeds', N'Manchester', N'Glasgow', N'Bristol', N'Cardiff', N'Belfast', N'York'),
       DATEADD(DAY, -(n % 1000), '2026-12-01')
FROM #n WHERE n <= 20000;

INSERT dbo.Products (ProductId, Name, Price, Stock)
SELECT n, CONCAT(N'Product ', n), 5 + (n % 95), 100000
FROM #n WHERE n <= 500;

INSERT dbo.Orders (CustomerId, OrderDate, Status, Total)
SELECT 1 + (n * 7919) % 20000, DATEADD(MINUTE, -(n * 3), '2026-12-21'), 1 + n % 3, 0
FROM #n;

INSERT dbo.OrderLines (OrderId, LineNumber, ProductId, Qty, Price)
SELECT o.OrderId, l.LineNumber, 1 + (o.OrderId * 31 + l.LineNumber * 17) % 500, 1 + (o.OrderId + l.LineNumber) % 4, 0
FROM dbo.Orders o
CROSS JOIN (VALUES (1), (2), (3)) l(LineNumber)
WHERE l.LineNumber <= 1 + o.OrderId % 3 + (o.OrderId % 2);

UPDATE ol SET Price = p.Price FROM dbo.OrderLines ol JOIN dbo.Products p ON p.ProductId = ol.ProductId;
UPDATE o SET Total = x.t FROM dbo.Orders o
JOIN (SELECT OrderId, SUM(Qty * Price) t FROM dbo.OrderLines GROUP BY OrderId) x ON x.OrderId = o.OrderId;
DROP TABLE #n;
GO
-- The app's stored procedures (what the load sessions call)
CREATE OR ALTER PROCEDURE dbo.GetCustomerOrders @CustomerId int AS
SET NOCOUNT ON;
SELECT TOP (20) o.OrderId, o.OrderDate, o.Status, o.Total, ol.LineNumber, ol.ProductId, ol.Qty
FROM dbo.Orders o JOIN dbo.OrderLines ol ON ol.OrderId = o.OrderId
WHERE o.CustomerId = @CustomerId ORDER BY o.OrderDate DESC;
GO
CREATE OR ALTER PROCEDURE dbo.GetProduct @ProductId int AS
SET NOCOUNT ON;
SELECT ProductId, Name, Price, Stock FROM dbo.Products WHERE ProductId = @ProductId;
GO
CREATE OR ALTER PROCEDURE dbo.SearchCustomers @City nvarchar(50) AS
SET NOCOUNT ON;
SELECT TOP (50) CustomerId, Name, CreatedAt FROM dbo.Customers WHERE City = @City ORDER BY CreatedAt DESC;
GO
CREATE OR ALTER PROCEDURE dbo.PlaceOrder @CustomerId int, @ProductId int, @Qty int AS
SET NOCOUNT ON; SET XACT_ABORT ON;
DECLARE @price decimal(10,2), @id int;
BEGIN TRAN;
    UPDATE dbo.Products SET Stock = Stock - @Qty, @price = Price WHERE ProductId = @ProductId;
    INSERT dbo.Orders (CustomerId, OrderDate, Status, Total) VALUES (@CustomerId, SYSDATETIME(), 1, @price * @Qty);
    SET @id = SCOPE_IDENTITY();
    INSERT dbo.OrderLines (OrderId, LineNumber, ProductId, Qty, Price) VALUES (@id, 1, @ProductId, @Qty, @price);
COMMIT;
GO
CREATE OR ALTER PROCEDURE dbo.UpdateOrderStatus @OrderId int AS
SET NOCOUNT ON;
UPDATE dbo.Orders SET Status = CASE WHEN Status < 3 THEN Status + 1 ELSE 3 END WHERE OrderId = @OrderId;
GO
CREATE OR ALTER PROCEDURE dbo.SalesReport @Days int AS
SET NOCOUNT ON;
SELECT ol.ProductId, SUM(ol.Qty) AS qty, SUM(ol.Qty * ol.Price) AS sales
INTO #sales
FROM dbo.Orders o JOIN dbo.OrderLines ol ON ol.OrderId = o.OrderId
WHERE o.OrderDate >= DATEADD(DAY, -@Days, '2026-12-21')
GROUP BY ol.ProductId;
SELECT TOP (25) s.ProductId, p.Name, s.qty, s.sales
FROM #sales s JOIN dbo.Products p ON p.ProductId = s.ProductId ORDER BY s.sales DESC;
GO
-- A big table, so a backup, a restore and an index rebuild take long enough to watch (about 3 GB)
ALTER DATABASE ToolkitShop MODIFY FILE (NAME = ToolkitShop, SIZE = 9000MB);
ALTER DATABASE ToolkitShop MODIFY FILE (NAME = ToolkitShop_log, SIZE = 5000MB);
GO
CREATE TABLE dbo.OrderHistory (
    HistoryId bigint       NOT NULL,
    OrderId   int          NOT NULL,
    ChangedAt datetime2(0) NOT NULL,
    Details   char(700)    NOT NULL,
    CONSTRAINT PK_OrderHistory PRIMARY KEY (HistoryId));
INSERT dbo.OrderHistory WITH (TABLOCK) (HistoryId, OrderId, ChangedAt, Details)
SELECT TOP (4000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), 1, '2026-12-01', 'Order status changed'
FROM sys.all_columns a CROSS JOIN sys.all_columns b;
GO
SELECT (SELECT COUNT(*) FROM dbo.Customers) customers, (SELECT COUNT(*) FROM dbo.Products) products,
       (SELECT COUNT(*) FROM dbo.Orders) orders, (SELECT COUNT(*) FROM dbo.OrderLines) order_lines;
GO
