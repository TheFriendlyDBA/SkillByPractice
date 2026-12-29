/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Removes the demo database and the Extended Events session.
*****************************************************************************************/
USE master;
GO
IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = 'FriendlyDBA_Timeouts') DROP EVENT SESSION FriendlyDBA_Timeouts ON SERVER;
GO
IF DB_ID('TimeoutDemo') IS NOT NULL BEGIN ALTER DATABASE TimeoutDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE TimeoutDemo; END
GO
