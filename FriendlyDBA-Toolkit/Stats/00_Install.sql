/*
       Author: The Friendly DBA
       Purpose: Installs sp_Stats in master.
                In SSMS turn on Query > SQLCMD Mode first, and change the path below
                to the folder where you saved the toolkit.
                Or open and run 01_sp_Stats.sql.

       Supported version: SQL Server 2017 and higher
*/
:setvar ToolkitPath "C:\FriendlyDBA-Toolkit"

:r $(ToolkitPath)\Stats\01_sp_Stats.sql

PRINT 'FriendlyDBA Toolkit - Stats tool installed in master.';
GO
