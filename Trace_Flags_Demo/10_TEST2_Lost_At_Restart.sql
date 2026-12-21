/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: a DBCC TRACEON flag is lost at restart; a -T startup flag is not.
Lab server: VM01 = the SECONDARY replica of AG01 (restarting a secondary does not fail the AG over).
RESTARTS THE SQL SERVER SERVICE TWICE. 12606 is already a startup flag (-T12606), 3226 is our test flag.

PART A  -> restart SQL Server (MSSQLSERVER) in SQL Server Configuration Manager -> PART B
-> SQL Server Configuration Manager (SQLServerManager16.msc): SQL Server Services >
   SQL Server (MSSQLSERVER) > Properties > Startup Parameters > type -T3226 (uppercase T, no space) > Add > OK
-> restart SQL Server (MSSQLSERVER) -> PART C
-> remove -T3226 again (08 ... -Remove), then admin prompt: net stop MSSQLSERVER /y,
   net start MSSQLSERVER /T3226, net start SQLSERVERAGENT (11_Command_Line_Start.md) -> PART D
*****************************************************************************************/

/* ===== PART A (before restart 1) ===== */
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACEON (3226, -1);
DBCC TRACESTATUS (-1);          -- 3226 (runtime) and 12606 (startup), both Global = 1
GO

/* ===== PART B (after restart 1) ===== */
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACESTATUS (-1);          -- 12606 survived, 3226 is gone
GO

/* ===== PART C (after -T3226 in Configuration Manager + restart 2) ===== */
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACESTATUS (-1);          -- both on, and we never ran DBCC TRACEON this time
EXEC sys.sp_readerrorlog 0, 1, N'Registry startup parameters';
GO

/* ===== PART D (after net start MSSQLSERVER /T3226: a one-off start) ===== */
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACESTATUS (-1);          -- 3226 on again, but only for this start
EXEC sys.sp_readerrorlog 0, 1, N'Startup parameters';   -- "Registry ..." and "Command Line ..." lines
GO
