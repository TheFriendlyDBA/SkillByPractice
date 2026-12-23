/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: LESS PARALLELISM
Problem:   the group allows 2 threads per query.
Symptoms:  no wait at all. effective_max_dop is 2, lower than the server allows.
Solution:  often this is what you want. Raise MAX_DOP only if the reports need it.
*****************************************************************************************/
USE master;
GO
-- the limit
ALTER WORKLOAD GROUP ReportsGroup WITH (MAX_DOP = 2);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
-- who is held back?
EXEC sp_Sessions @showResourceGovernor = 1;
GO
-- the fix
ALTER WORKLOAD GROUP ReportsGroup WITH (MAX_DOP = 0);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
