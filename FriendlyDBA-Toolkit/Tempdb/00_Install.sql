/*
       Author: The Friendly DBA
       Purpose: Installs the tempdb tools in master, in the right order.
                In SSMS turn on Query > SQLCMD Mode first, and change the path below
                to the folder where you saved the toolkit.
                Or open and run the four scripts one after another.

       Needs: Sessions\01_fn_GetSessionsActivity.sql (installed first below)
       Supported version: SQL Server 2017 and higher
*/
:setvar ToolkitPath "C:\FriendlyDBA-Toolkit"

:r $(ToolkitPath)\Sessions\01_fn_GetSessionsActivity.sql
:r $(ToolkitPath)\Tempdb\01_fn_GetTempdbUsage.sql
:r $(ToolkitPath)\Tempdb\02_sp_Tempdb.sql

PRINT 'FriendlyDBA Toolkit - tempdb tools installed in master.';
GO
