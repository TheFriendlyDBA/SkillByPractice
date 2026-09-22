/*****************************************************************************************
SETUP: creates (or recreates) the VarcharLengthDemo database used by all three scenario
files. Run this once before any scenario file. Safe to re-run at any time -- it drops and
recreates the database, so re-running it also resets every scenario back to a clean state.
*****************************************************************************************/

IF DB_ID('VarcharLengthDemo') IS NOT NULL
BEGIN
    ALTER DATABASE VarcharLengthDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE VarcharLengthDemo;
END
GO

CREATE DATABASE VarcharLengthDemo;
GO
