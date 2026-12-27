/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops only what this video created. The big SalesLab tables stay for the next video.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.Orders1M;
DROP INDEX IF EXISTS IX_Orders_Customer_Date ON dbo.Orders;
GO
