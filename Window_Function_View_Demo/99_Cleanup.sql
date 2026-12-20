/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the WindowViewDemo database.
*****************************************************************************************/

USE master;
GO

IF DB_ID('WindowViewDemo') IS NOT NULL
BEGIN
    ALTER DATABASE WindowViewDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE WindowViewDemo;
END
GO
