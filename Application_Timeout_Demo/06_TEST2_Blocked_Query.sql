/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM : a payment, one small UPDATE, gets the same "Execution Timeout Expired".
SYMPTOMS: 30 seconds of waiting, almost no CPU.
SOLUTION: find the session that holds the lock. The payment query is fine.
Run 2a, then the app:  .\OrderApp.ps1 -Server YourLabServer -Test 2
*****************************************************************************************/
USE TimeoutDemo;
GO
-- 2a. Somebody changes customer 7 and forgets the COMMIT
BEGIN TRANSACTION;
UPDATE dbo.Customers SET CustomerName = 'New name' WHERE CustomerID = 7;
GO
-- 2b. While the app waits: who blocks whom?
SELECT r.session_id, s.program_name AS app, r.wait_type, r.wait_time AS waited_ms, r.blocking_session_id
FROM sys.dm_exec_requests AS r
JOIN sys.dm_exec_sessions AS s ON s.session_id = r.session_id
WHERE r.blocking_session_id <> 0;
GO
-- 2c. After 30 seconds: the app, the events, Query Store
SELECT AppCall, Waited_ms, ErrorNumber, ErrorText FROM dbo.AppLog WHERE Test = 'TEST 2';
EXEC dbo.ShowTimeouts;
EXEC dbo.ShowQueryStore;
GO
-- 2d. The fix: end the open transaction
ROLLBACK;
GO
