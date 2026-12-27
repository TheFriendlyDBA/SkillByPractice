/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the SalesLab database.
*****************************************************************************************/

USE master;
GO

IF DB_ID('SalesLab') IS NOT NULL
BEGIN
    ALTER DATABASE SalesLab SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SalesLab;
END
GO
