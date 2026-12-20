/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the SpoolDemo database.
*****************************************************************************************/

USE master;
GO

IF DB_ID('SpoolDemo') IS NOT NULL
BEGIN
    ALTER DATABASE SpoolDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SpoolDemo;
END
GO
