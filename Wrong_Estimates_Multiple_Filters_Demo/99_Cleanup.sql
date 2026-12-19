/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the EstimateDemo database.
*****************************************************************************************/

USE master;
GO

IF DB_ID('EstimateDemo') IS NOT NULL
BEGIN
    ALTER DATABASE EstimateDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE EstimateDemo;
END
GO
