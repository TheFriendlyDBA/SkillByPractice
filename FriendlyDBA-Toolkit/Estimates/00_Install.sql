/*
       Author: The Friendly DBA
       Purpose: Installs sp_Estimates in master, with the Sessions function it needs.
                In SSMS turn on Query > SQLCMD Mode first, and change the path below
                to the folder where you saved the toolkit.
                Or open and run the two scripts one after another.

       Supported version: SQL Server 2017 and higher
*/
:setvar ToolkitPath "C:\FriendlyDBA-Toolkit"

:r $(ToolkitPath)\Sessions\01_fn_GetSessionsActivity.sql
:r $(ToolkitPath)\Estimates\01_sp_Estimates.sql

PRINT 'FriendlyDBA Toolkit - Estimates tool installed in master.';
GO
