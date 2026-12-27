/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops what this video made. The SalesLab database and its other tables stay.
Subscriptions stays too: remove the two dashes to drop it.
*****************************************************************************************/

USE SalesLab;
GO

DROP INDEX IF EXISTS IX_Subscriptions_Dates ON dbo.Subscriptions;
DROP TABLE IF EXISTS dbo.ReportMonths;
-- DROP TABLE IF EXISTS dbo.Subscriptions;
GO
