/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops what this video added and gives free disk space back.
It keeps the SalesLab database, dbo.Customers and dbo.Orders for the next videos.
*****************************************************************************************/

USE SalesLab;
GO
DROP TABLE IF EXISTS dbo.OrderImport, dbo.OrderImport_New, dbo.OrderImport_Old, dbo.Import5, dbo.Import100,
                     dbo.SwapDemo, dbo.SwapDemo_New, dbo.DeletedOrders;
DROP PROCEDURE IF EXISTS dbo.ResetImport, dbo.ShowCost, dbo.CheckImport;
GO
CHECKPOINT;
DBCC SHRINKFILE (SalesLab_log, 1024) WITH NO_INFOMSGS;
DBCC SHRINKFILE (SalesLab, TRUNCATEONLY) WITH NO_INFOMSGS;   -- frees only the end of the file, moves no pages
GO
