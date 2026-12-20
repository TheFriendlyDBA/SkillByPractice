/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the AdaptiveJoinDemo database. Run it on every server where you ran 01.
*****************************************************************************************/

USE master;
GO

IF DB_ID('AdaptiveJoinDemo') IS NOT NULL
BEGIN
    ALTER DATABASE AdaptiveJoinDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE AdaptiveJoinDemo;
END
GO
