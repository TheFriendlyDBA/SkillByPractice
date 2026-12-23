/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: THE CPU CAP (the hidden one)
Problem:   the pool is capped at 10 percent CPU, even when the server is quiet.
Symptoms:  slow reports and NO wait on the session. Only the pool counters show it.
Solution:  raise CAP_CPU_PERCENT, or use MAX_CPU_PERCENT, which only limits under pressure.
*****************************************************************************************/
USE master;
GO
-- the limit
ALTER RESOURCE POOL ReportsPool WITH (MAX_MEMORY_PERCENT = 100, CAP_CPU_PERCENT = 10);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
-- who is held back?
EXEC sp_Sessions @showResourceGovernor = 1;
GO
-- the fix
ALTER RESOURCE POOL ReportsPool WITH (CAP_CPU_PERCENT = 100, MAX_CPU_PERCENT = 50);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
