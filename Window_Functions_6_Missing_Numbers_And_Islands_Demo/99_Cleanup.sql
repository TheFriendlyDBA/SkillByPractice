/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops only the tables of this video. Customers and Orders stay for the other videos.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.Invoices, dbo.Numbers, dbo.StoreDays, dbo.Calendar;
GO
