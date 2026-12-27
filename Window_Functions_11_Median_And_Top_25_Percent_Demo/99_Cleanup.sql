/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops this video's two tables and their indexes. SalesLab and its other tables stay.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.DeliveriesSmall;
DROP TABLE IF EXISTS dbo.Deliveries;
GO
