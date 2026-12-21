/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops every database the Query Store scripts create:
  QueryStoreDemo (01), QS_SettingsLab (B), QS_VersionCheck (B2), QueryStoreDemo_Copy (G4),
  and the old QueryStoreDemo_DefaultCheck. The test user qs_reader lived inside QS_SettingsLab,
  so it goes with that database.
Not deleted: the backup file from G4 (QueryStoreDemo_copy.bak in the instance's default backup
folder). The last query below shows its path; delete it yourself in File Explorer.
*****************************************************************************************/

USE master;
GO
DECLARE @db sysname, @sql nvarchar(max);
DECLARE d CURSOR LOCAL FAST_FORWARD FOR
    SELECT name FROM sys.databases
    WHERE name IN (N'QueryStoreDemo', N'QueryStoreDemo_Copy', N'QS_SettingsLab',
                   N'QS_VersionCheck', N'QueryStoreDemo_DefaultCheck');
OPEN d; FETCH NEXT FROM d INTO @db;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'ALTER DATABASE ' + QUOTENAME(@db) + N' SET SINGLE_USER WITH ROLLBACK IMMEDIATE; '
             + N'DROP DATABASE ' + QUOTENAME(@db) + N';';
    EXEC sys.sp_executesql @sql;
    SELECT @db AS dropped;
    FETCH NEXT FROM d INTO @db;
END
CLOSE d; DEALLOCATE d;
GO
-- Where the G4 backup file is (delete it yourself)
SELECT CAST(SERVERPROPERTY('InstanceDefaultBackupPath') AS nvarchar(512)) AS backup_folder;
GO
