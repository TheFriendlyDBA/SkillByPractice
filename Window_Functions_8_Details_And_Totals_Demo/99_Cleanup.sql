/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops what this video added to SalesLab. The Orders and Customers tables stay for the next video.
*****************************************************************************************/

USE SalesLab;
GO
DROP INDEX IF EXISTS IX_Orders_Customer_Amount ON dbo.Orders;
DROP FUNCTION IF EXISTS dbo.CustomerTotal;
DROP TABLE IF EXISTS dbo.OrdersByYear;
IF EXISTS (SELECT 1 FROM sys.partition_schemes   WHERE name = 'PS_OrderYear') DROP PARTITION SCHEME PS_OrderYear;
IF EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = 'PF_OrderYear') DROP PARTITION FUNCTION PF_OrderYear;
GO
