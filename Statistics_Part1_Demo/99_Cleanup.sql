/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Removes the demo database.
*****************************************************************************************/
USE master;
GO
ALTER DATABASE StatisticsDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE StatisticsDemo;
GO
