/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drop TempdbDemo and turn memory-optimized tempdb metadata off again.
The setting change needs one more restart of the instance to take effect.
*****************************************************************************************/
USE master;
GO
IF DB_ID(N'TempdbDemo') IS NOT NULL
BEGIN
    ALTER DATABASE TempdbDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TempdbDemo;
END
GO
ALTER SERVER CONFIGURATION SET MEMORY_OPTIMIZED TEMPDB_METADATA = OFF;
GO
