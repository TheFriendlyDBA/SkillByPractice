/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP for this video: drops only its index. Keep SalesLab for the next videos.
Finished with the series? The last lines drop the whole database (remove the comment marks).
*****************************************************************************************/

USE SalesLab;
GO

DROP INDEX IF EXISTS IX_Orders_Customer_Date ON dbo.Orders;
GO

-- USE master;
-- ALTER DATABASE SalesLab SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
-- DROP DATABASE SalesLab;
