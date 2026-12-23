/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: TOO MANY REQUESTS
Problem:   the group may run 2 requests at once, and 8 reports arrive.
Symptoms:  RESMGR_THROTTLED, group_queued_requests above 0.
Solution:  raise GROUP_MAX_REQUESTS, or make the reports shorter.
*****************************************************************************************/
USE master;
GO
-- the limit
ALTER WORKLOAD GROUP ReportsGroup WITH (GROUP_MAX_REQUESTS = 2);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
-- who is held back?
EXEC sp_Sessions @showResourceGovernor = 1;
GO
-- the fix
ALTER WORKLOAD GROUP ReportsGroup WITH (GROUP_MAX_REQUESTS = 0);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
