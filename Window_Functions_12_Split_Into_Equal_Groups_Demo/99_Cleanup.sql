/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops only this video's table. SalesLab stays for the other videos of the series.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.CustomerOrders;
GO
