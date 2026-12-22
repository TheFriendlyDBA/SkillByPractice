/*
       Author: The Friendly DBA
       Purpose: Installs the Sessions tools in master, in the right order.
                In SSMS turn on Query > SQLCMD Mode first, and change the path below
                to the folder where you saved the scripts.
                Or open and run 01, 02 and 03 one after another.

       Supported version: SQL Server 2017 and higher
*/
:setvar ToolkitPath "C:\FriendlyDBA-Toolkit\Sessions"

:r $(ToolkitPath)\01_fn_GetSessionsActivity.sql
:r $(ToolkitPath)\02_sp_Sessions.sql
:r $(ToolkitPath)\03_fn_GetLockInfo.sql

PRINT 'FriendlyDBA Toolkit - Sessions tools installed in master.';
GO
