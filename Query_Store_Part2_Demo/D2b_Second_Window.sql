/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION D2, SECOND WINDOW: the other session for the lock timeout and the deadlock in D_Runtime_Data.sql
Open this in a second query window (same database).
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- Part 1 (lock timeout): run this FIRST. It holds a lock on customer 5 for 10 seconds.
-- Then, within 10 seconds, run the LOCK_TIMEOUT block in window 1.
BEGIN TRAN;
UPDATE dbo.Customers SET CreditLimit = CreditLimit WHERE CustomerID = 5;
WAITFOR DELAY '00:00:10';
COMMIT;
GO

-- Part 2 (deadlock): start the deadlock block in window 1, then run this within 5 seconds.
-- Window 1 locks customer 3 then wants 4; this window locks 4 then wants 3. One of them loses.
BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.Customers SET Country = Country WHERE CustomerID = 4;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Customers SET Country = Country WHERE CustomerID = 3;
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    SELECT ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;   -- 1205 if chosen as victim
END CATCH;
GO
