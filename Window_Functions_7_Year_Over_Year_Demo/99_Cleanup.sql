/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops only what this video made. The shared tables of the series stay.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.ProductSales;
DROP TABLE IF EXISTS dbo.SalesProducts;
DROP TABLE IF EXISTS dbo.Months;
DROP TABLE IF EXISTS dbo.OrdersSample;
GO
