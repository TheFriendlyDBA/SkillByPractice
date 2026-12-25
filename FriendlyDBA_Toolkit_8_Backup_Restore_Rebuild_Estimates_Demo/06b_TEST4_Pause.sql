/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4, the pause: run this in a second window while the rebuild is running.
*****************************************************************************************/
USE ToolkitShop;
GO
ALTER INDEX PK_OrderHistory ON dbo.OrderHistory PAUSE;
GO
