/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the SargDemo database.
*****************************************************************************************/

USE master;
GO

IF DB_ID('SargDemo') IS NOT NULL
BEGIN
    ALTER DATABASE SargDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SargDemo;
END
GO
