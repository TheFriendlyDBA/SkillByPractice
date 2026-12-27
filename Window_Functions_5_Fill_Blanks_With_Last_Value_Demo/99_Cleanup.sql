/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the two tables of this video. The rest of SalesLab stays.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.DailyPrices;
DROP TABLE IF EXISTS dbo.Products;
GO
