/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: stop Start-ShopLoad.ps1 first, then run this. Delete ToolkitShop.bak from the
default backup folder yourself.
*****************************************************************************************/
USE master;
GO
IF DB_ID('ToolkitShop_Copy') IS NOT NULL
    ALTER DATABASE ToolkitShop_Copy SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE IF EXISTS ToolkitShop_Copy;
GO
IF DB_ID('ToolkitShop') IS NOT NULL
    ALTER DATABASE ToolkitShop SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE IF EXISTS ToolkitShop;
GO
