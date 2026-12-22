/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: stop Start-ShopLoad.ps1 first, ROLLBACK the 03 window, cancel 02, then run this.
Drops the ToolkitShop database.
*****************************************************************************************/
USE master;
GO
IF DB_ID(N'ToolkitShop') IS NOT NULL
BEGIN
    ALTER DATABASE ToolkitShop SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ToolkitShop;
END
GO
