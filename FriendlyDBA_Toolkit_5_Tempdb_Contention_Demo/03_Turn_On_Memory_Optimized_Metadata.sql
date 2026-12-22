/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

THE SOLUTION: MEMORY-OPTIMIZED TEMPDB METADATA (SQL Server 2019 and later)
The tempdb system tables move into memory-optimized tables: no page latches on them.
It takes effect only after a restart of the instance. Undo: 99_Cleanup.sql (OFF + restart).
*****************************************************************************************/
ALTER SERVER CONFIGURATION SET MEMORY_OPTIMIZED TEMPDB_METADATA = ON;
GO
-- still 0: the change needs a restart
SELECT SERVERPROPERTY('IsTempdbMetadataMemoryOptimized') AS memory_optimized_now;
GO
