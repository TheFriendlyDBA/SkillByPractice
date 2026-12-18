/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the DBA runs the same call in SSMS. The app just took seconds for carrier 1
(TEST 1, 02_The_App.ps1). Here it finishes almost at once.

Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE ShippingDemo;
GO

-- SSMS connects with ARITHABORT ON. The app runs with it OFF.
SELECT CASE WHEN @@OPTIONS & 64 = 64 THEN 'ON' ELSE 'OFF' END AS ArithAbort_In_This_Window;
GO

SET STATISTICS TIME ON;
EXEC dbo.usp_GetShipmentsByCarrier @CarrierID = 1;
SET STATISTICS TIME OFF;
GO
-- Messages tab: elapsed time is low. The plan is a Clustered Index Scan, compiled for
-- carrier 1. SSMS did not reuse the app's plan: it built its own.
