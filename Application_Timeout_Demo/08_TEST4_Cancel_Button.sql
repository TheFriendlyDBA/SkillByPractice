/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM : is every cancelled query a timeout? No.
SYMPTOMS: the Cancel button writes the same events.
SOLUTION: look at the time. A timeout is a round number, a person is not.
*****************************************************************************************/
USE TimeoutDemo;
GO
-- 4a. Run this, wait some seconds, and press Cancel
EXEC dbo.CustomerReport @CustomerID = 1;
GO
-- 4b. All cancelled queries of today
EXEC dbo.ShowTimeouts;
GO
