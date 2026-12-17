/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: removes the demo database. Safe to run at any time.
*****************************************************************************************/

USE master;
GO

IF DB_ID('ParameterSniffingDemo') IS NOT NULL
BEGIN
    ALTER DATABASE ParameterSniffingDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ParameterSniffingDemo;
END
GO
