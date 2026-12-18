/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: make SSMS behave like the app. With ARITHABORT OFF this window matches the app's
cache key, so it reuses the app's plan and is just as slow. Now the problem reproduces.

Keep "Include Actual Execution Plan" (Ctrl+M) on.
*****************************************************************************************/

USE ShippingDemo;
GO

SET ARITHABORT OFF;
GO

SET STATISTICS TIME ON;
EXEC dbo.usp_GetShipmentsByCarrier @CarrierID = 1;
SET STATISTICS TIME OFF;
GO
-- Execution plan: Index Seek + Key Lookup, 300,000 lookups on a single thread.
-- Right-click the SELECT operator > Properties > Parameter List:
--   Parameter Compiled Value = 150 (the small carrier), Runtime Value = 1.

-- Put this window back to the SSMS default.
SET ARITHABORT ON;
GO
