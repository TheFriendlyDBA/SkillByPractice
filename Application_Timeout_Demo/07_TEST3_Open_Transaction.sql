/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM : the timeout is over, but now other users are blocked.
SYMPTOMS: a sleeping session with an open transaction.
SOLUTION: SET XACT_ABORT ON, and roll back in the app.
Run the app:  .\OrderApp.ps1 -Server YourLabServer -Test 3
Then again:   .\OrderApp.ps1 -Server YourLabServer -Test 3 -XactAbort
*****************************************************************************************/
USE TimeoutDemo;
GO
-- 3a. The app got its timeout. What did it leave behind?
SELECT TOP (1) AppCall, Waited_ms, ErrorNumber, ErrorText FROM dbo.AppLog WHERE Test = 'TEST 3' ORDER BY LogID DESC;

SELECT session_id, program_name AS app, status, open_transaction_count AS open_transactions
FROM sys.dm_exec_sessions
WHERE program_name = 'OrderApp' AND database_id = DB_ID();
GO
-- 3b. Another user reads customer 9
SET LOCK_TIMEOUT 5000;
SELECT CustomerID, Balance FROM dbo.Customers WHERE CustomerID = 9;
GO
