/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION E: WAIT STATISTICS PER QUERY (SQL Server 2017+)
Problem:  Server-wide waits (sys.dm_os_wait_stats) say "lots of LCK_M_S" but not WHICH query waited.
Solution: Query Store keeps waits per plan, per interval, grouped into 24 categories.
          WAIT_STATS_CAPTURE_MODE = ON (default ON from 2017).

Needs: 01 + 03/04/05 (TEST 3 = Lock waits) + D (Buffer IO, Tran Log IO, Parallelism).
E4 Network IO: run the slow-reader step below. Only waits during EXECUTION are recorded
(not during compile), and times are in milliseconds here (not microseconds).
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- E1. The 24 wait categories and the wait types in each (Microsoft's sys.query_store_wait_stats page;
--     WAITFOR is 'User Wait', so a WAITFOR DELAY does not count as a real problem)
SELECT v.wait_category, v.category_name, v.main_wait_types
FROM (VALUES
 ( 0, 'Unknown',            'Unknown'),
 ( 1, 'CPU',                'SOS_SCHEDULER_YIELD'),
 ( 2, 'Worker Thread',      'THREADPOOL'),
 ( 3, 'Lock',               'LCK_M_%'),
 ( 4, 'Latch',              'LATCH_%'),
 ( 5, 'Buffer Latch',       'PAGELATCH_%'),
 ( 6, 'Buffer IO',          'PAGEIOLATCH_%'),
 ( 7, 'Compilation',        'RESOURCE_SEMAPHORE_QUERY_COMPILE'),
 ( 8, 'SQL CLR',            'CLR%, SQLCLR%'),
 ( 9, 'Mirroring',          'DBMIRROR%'),
 (10, 'Transaction',        'XACT%, DTC%, TRAN_MARKLATCH_%, MSQL_XACT_%, TRANSACTION_MUTEX'),
 (11, 'Idle',               'SLEEP_%, LAZYWRITER_SLEEP, SQLTRACE_BUFFER_FLUSH, XE_TIMER_EVENT, CHECKPOINT_QUEUE, LOGMGR_QUEUE, ...'),
 (12, 'Preemptive',         'PREEMPTIVE_%'),
 (13, 'Service Broker',     'BROKER_% (but not BROKER_RECEIVE_WAITFOR)'),
 (14, 'Tran Log IO',        'LOGMGR, LOGBUFFER, LOGMGR_RESERVE_APPEND, LOGMGR_FLUSH, LOGMGR_PMM_LOG, CHKPT, WRITELOG'),
 (15, 'Network IO',         'ASYNC_NETWORK_IO, NET_WAITFOR_PACKET, PROXY_NETWORK_IO, EXTERNAL_SCRIPT_NETWORK_IOF'),
 (16, 'Parallelism',        'CXCONSUMER, CXPACKET, CXSYNC_CONSUMER, CXSYNC_PORT, EXCHANGE, HT%, BMP%, BP%'),
 (17, 'Memory',             'RESOURCE_SEMAPHORE, CMEMTHREAD, CMEMPARTITIONED, EE_PMOLOCK, MEMORY_ALLOCATION_EXT, RESERVED_MEMORY_ALLOCATION_EXT, MEMORY_GRANT_UPDATE'),
 (18, 'User Wait',          'WAITFOR, WAIT_FOR_RESULTS, BROKER_RECEIVE_WAITFOR'),
 (19, 'Tracing',            'TRACEWRITE, SQLTRACE_LOCK, SQLTRACE_FILE_BUFFER, SQLTRACE_FILE_WRITE_IO_COMPLETION, QUERY_TRACEOUT, ...'),
 (20, 'Full Text Search',   'FT_RESTART_CRAWL, FULLTEXT GATHERER, MSSEARCH, FT_METADATA_MUTEX, FT_MASTER_MERGE, ...'),
 (21, 'Other Disk IO',      'ASYNC_IO_COMPLETION, IO_COMPLETION, BACKUPIO, WRITE_COMPLETION, IO_QUEUE_LIMIT, IO_RETRY'),
 (22, 'Replication',        'SE_REPL_%, REPL_%, HADR_% (but not HADR_THROTTLE_LOG_RATE_GOVERNOR), PWAIT_HADR_%, REPLICA_WRITES, ...'),
 (23, 'Log Rate Governor',  'LOG_RATE_GOVERNOR, POOL_LOG_RATE_GOVERNOR, HADR_THROTTLE_LOG_RATE_GOVERNOR, INSTANCE_LOG_RATE_GOVERNOR, RBIO_RG_%')
) AS v(wait_category, category_name, main_wait_types);
GO

-- E4. Network IO: an application that reads results slowly makes SQL Server wait (ASYNC_NETWORK_IO).
-- Lab: lab\app_client.ps1 reads this query with a 2 ms pause per row (like a slow app):
--   .\app_client.ps1 -Server VM05 -Query "SELECT TOP (5000) OrderID, OrderDate, Amount, Filler FROM dbo.Orders ORDER BY OrderID;" -ReadDelayMs 2
-- In SSMS, returning a very large result to the grid can show the same wait (SSMS is the slow client).
-- Tran Log IO: the log flush (WRITELOG) happens at COMMIT, after the statement ends, so Query Store
-- shows almost none of it for single-statement transactions (lab: 1 ms for 3,000 small updates).
GO

-- E2-E4. Waits per query: which query waited on what, and for how long
SELECT ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       q.query_id, ws.plan_id,
       ws.wait_category_desc,
       SUM(ws.total_query_wait_time_ms)  AS total_wait_ms,
       CAST(SUM(ws.total_query_wait_time_ms) * 1.0
            / NULLIF(MAX(x.execs), 0) AS decimal(12,1)) AS wait_ms_per_execution,
       MAX(ws.max_query_wait_time_ms)    AS longest_wait_ms
FROM sys.query_store_wait_stats AS ws
JOIN sys.query_store_plan       AS p  ON p.plan_id = ws.plan_id
JOIN sys.query_store_query      AS q  ON q.query_id = p.query_id
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
CROSS APPLY (SELECT SUM(rs.count_executions) AS execs
             FROM sys.query_store_runtime_stats AS rs WHERE rs.plan_id = ws.plan_id) AS x
WHERE qt.query_sql_text NOT LIKE N'%query[_]store%'
GROUP BY q.object_id, q.query_id, ws.plan_id, ws.wait_category_desc
ORDER BY total_wait_ms DESC;
-- Lab (VM05, 2025): slow reader = Network IO 47,798 ms; SalesByMonth = Lock 26,910 ms (TEST 3);
-- lock timeout + deadlock updates = Lock; MAXDOP 4 query = Parallelism; memory grants = Memory; CPU everywhere.
-- Buffer IO after DROPCLEANBUFFERS was tiny (fast disk + read-ahead): waits show what really happened.
GO

-- E5. Waits by category for the whole database (what the "Query Wait Statistics" report shows)
SELECT ws.wait_category_desc,
       SUM(ws.total_query_wait_time_ms)  AS total_wait_ms,
       COUNT(DISTINCT p.query_id)        AS queries_that_waited
FROM sys.query_store_wait_stats AS ws
JOIN sys.query_store_plan       AS p ON p.plan_id = ws.plan_id
GROUP BY ws.wait_category_desc
ORDER BY total_wait_ms DESC;
GO
-- Compare: the server-wide view has no idea which query waited
SELECT TOP (5) wait_type, wait_time_ms, waiting_tasks_count
FROM sys.dm_os_wait_stats
WHERE wait_type LIKE N'LCK_M_%' OR wait_type LIKE N'PAGEIOLATCH_%' OR wait_type IN (N'WRITELOG', N'ASYNC_NETWORK_IO', N'CXPACKET')
ORDER BY wait_time_ms DESC;
GO
