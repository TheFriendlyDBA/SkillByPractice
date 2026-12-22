/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2b: A NIGHTLY PRICE JOB
Problem:  with snapshot isolation on, every change keeps the old row in the version store
          in tempdb. The price job raises every price by 1%.
Requires: ToolkitShop (01).
*****************************************************************************************/
USE ToolkitShop;
GO
UPDATE dbo.OrderLines SET Price = Price * 1.01;
