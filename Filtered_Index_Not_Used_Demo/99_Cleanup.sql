/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the FilteredIndexDemo database.
*****************************************************************************************/

USE master;
GO

IF DB_ID('FilteredIndexDemo') IS NOT NULL
BEGIN
    ALTER DATABASE FilteredIndexDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE FilteredIndexDemo;
END
GO
