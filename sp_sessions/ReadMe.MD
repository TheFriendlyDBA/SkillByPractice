**Updated December 2026:** these scripts were rewritten and are now part of the
**FriendlyDBA Toolkit**, together with new tempdb tools. Get the newest versions, docs and test
scripts there: [FriendlyDBA-Toolkit](../FriendlyDBA-Toolkit). The copies below are the same
current versions (SQL Server 2017 and higher). Re-running them upgrades the older versions in place.

In your test or lab SQL Server environment, run the scripts in **master** in the following order:

01\_fn\_GetSessionsActivity.sql  
Creates a function that returns detailed information about every user session on the SQL Server instance: running time, waits, query text, SQL Agent job names and a ready-to-run query plan lookup.

02\_sp\_Sessions.sql  
Creates a stored procedure that uses the above function: a blocking tree first (lead blocker, level, chain, sessions blocked), then every session. Use @showThreadLevelDetail = 1 to see every thread of a parallel query. Use @showResourceGovernor = 1 to see which sessions Resource Governor is holding back.

03\_fn\_GetLockInfo.sql  
Creates a function that shows which locks each session holds or waits for, with database and table names, lock counts and who blocks each waiting lock.