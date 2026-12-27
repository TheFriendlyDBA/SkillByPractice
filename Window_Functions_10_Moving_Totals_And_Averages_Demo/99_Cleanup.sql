/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops only the four tables of this video. Orders and the other shared tables stay.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS dbo.CustomerMonths1M, dbo.CustomerMonths, dbo.StoreDailySales, dbo.SalesMonths;
GO
