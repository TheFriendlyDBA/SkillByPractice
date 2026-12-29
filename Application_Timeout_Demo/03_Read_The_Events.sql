/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

One row per cancelled query: the completed event and the attention of the same session, side by side.
  total_ms    = the whole call: query + rollback
  rollback_ms = duration of the attention: cancel + rollback only
  ran_ms      = total_ms - rollback_ms: compare this one with the timeout of the app
*****************************************************************************************/
USE TimeoutDemo;
GO
CREATE OR ALTER PROCEDURE dbo.ShowTimeouts AS
SET NOCOUNT ON;
SELECT CAST(t.target_data AS xml) AS d INTO #raw
FROM sys.dm_xe_sessions AS s
JOIN sys.dm_xe_session_targets AS t ON t.event_session_address = s.address
WHERE s.name = 'FriendlyDBA_Timeouts' AND t.target_name = 'ring_buffer';

SELECT x.e.value('(action[@name="event_sequence"]/value)[1]', 'bigint')         AS seq,
       x.e.value('@timestamp', 'datetime2(0)')                                  AS utc_time,
       x.e.value('@name', 'varchar(30)')                                        AS event_name,
       x.e.value('(action[@name="session_id"]/value)[1]', 'int')                AS session_id,
       x.e.value('(action[@name="client_app_name"]/value)[1]', 'nvarchar(128)') AS app,
       x.e.value('(data[@name="duration"]/value)[1]', 'bigint') / 1000          AS duration_ms,
       x.e.value('(data[@name="cpu_time"]/value)[1]', 'bigint') / 1000          AS cpu_ms,
       COALESCE(x.e.value('(data[@name="statement"]/value)[1]', 'nvarchar(max)'),
                x.e.value('(data[@name="batch_text"]/value)[1]', 'nvarchar(max)')) AS query_text
INTO #events
FROM #raw CROSS APPLY d.nodes('/RingBufferTarget/event') AS x(e);

SELECT CASE WHEN app LIKE 'Microsoft SQL Server Management Studio%' THEN 'SSMS' ELSE app END AS app,
       session_id, total_ms, rollback_ms, total_ms - rollback_ms AS ran_ms, cpu_ms,
       LEFT(REPLACE(REPLACE(query_text, CHAR(13), ' '), CHAR(10), ' '), 45) AS query_text
FROM (SELECT seq, app, session_id, event_name, duration_ms AS total_ms, cpu_ms, query_text,
             LEAD(event_name)  OVER (PARTITION BY session_id ORDER BY seq) AS next_event,
             LEAD(duration_ms) OVER (PARTITION BY session_id ORDER BY seq) AS rollback_ms
      FROM #events) AS e
WHERE event_name <> 'attention' AND next_event = 'attention'
ORDER BY seq;
GO
