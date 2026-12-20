/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the RowGoalDemo database.
*****************************************************************************************/

USE master;
GO

IF DB_ID('RowGoalDemo') IS NOT NULL
BEGIN
    ALTER DATABASE RowGoalDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE RowGoalDemo;
END
GO
