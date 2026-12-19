/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the OrderPickDemo database. Run it on each instance you used.
*****************************************************************************************/

USE master;
GO

IF DB_ID('OrderPickDemo') IS NOT NULL
BEGIN
    ALTER DATABASE OrderPickDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE OrderPickDemo;
END
GO
