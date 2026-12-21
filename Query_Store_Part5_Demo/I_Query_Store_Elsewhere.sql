/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION I: QUERY STORE ELSEWHERE - READABLE SECONDARIES, TEST SERVERS, UPGRADES, EXTENDED EVENTS
Problem:  Query Store lives inside one database on one server. What about AG secondaries,
          a test copy, an upgrade, or catching a forcing failure the moment it happens?
Symptoms: a forced plan stops being used and nobody notices; queries on a secondary are invisible.
Solution: replica views (2022+), backup/restore (any version), the upgrade steps, and the
          Query Store Extended Events (one small session).

Needs: 01 + 03 + 04 (QueryStoreDemo). Run one section at a time.
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- I1. QUERY STORE ON READABLE SECONDARIES (2022 with trace flag 12606, 2025 on by default)
-- Each replica sends its runtime data to the primary; every row carries a replica_group_id.
SELECT replica_group_id, role_type, replica_name
FROM sys.query_store_replicas;                 -- the replica groups (1 = Primary)
-- Force a plan only on secondaries (replica_group_id from the view above):
--   EXEC sys.sp_query_store_force_plan @query_id = 2, @plan_id = 2, @replica_group_id = 2;
-- Where is each plan forced?
SELECT plan_forcing_location_id, query_id, plan_id, replica_group_id
FROM sys.query_store_plan_forcing_locations;
GO

-- I2. ANALYSE PRODUCTION DATA ON A TEST SERVER (2016+): Query Store is inside the database,
-- so a backup carries every query, plan, number and forced plan. Restore it as a copy on a
-- test server and run the reports there (shown in part 4, section G4).

-- I3. UPGRADE SAFELY WITH QUERY STORE (Microsoft's steps)
--   1. Upgrade the server, keep the database at its OLD compatibility level.
--   2. Turn Query Store on (READ_WRITE) and let it collect a normal business cycle.
--   3. Raise the compatibility level.
--   4. Regressed Queries report: force the last good plan for anything that got slower
--      (or let automatic tuning do it), then fix those queries properly.
SELECT name, compatibility_level FROM sys.databases WHERE name = DB_NAME();
GO

-- I4. EXTENDED EVENTS FOR QUERY STORE: every event in the qds package
-- Lab count: 2017 = 90 events, 2019 = 95, 2022 = 112, 2025 = 119.
SELECT o.name, o.description
FROM sys.dm_xe_objects AS o
JOIN sys.dm_xe_packages AS p ON p.guid = o.package_guid
WHERE p.name = 'qds' AND o.object_type = 'event'
  AND (o.name LIKE '%forcing%' OR o.name LIKE '%hints_application%' OR o.name LIKE 'automatic_tuning_state%')
ORDER BY o.name;
GO
-- One small session: catch every forcing failure as it happens
IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = N'QS_Forcing_Failed')
    DROP EVENT SESSION QS_Forcing_Failed ON SERVER;
CREATE EVENT SESSION QS_Forcing_Failed ON SERVER
ADD EVENT qds.query_store_plan_forcing_failed
ADD TARGET package0.ring_buffer;
ALTER EVENT SESSION QS_Forcing_Failed ON SERVER STATE = START;
GO
-- Make forcing fail on purpose (as in part 4): force the seek plan, drop the index it needs
DECLARE @query_id bigint, @plan_id bigint;
SELECT TOP (1) @query_id = q.query_id, @plan_id = p.plan_id
FROM sys.query_store_query AS q JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders') AND p.query_plan LIKE N'%Lookup="1"%'
ORDER BY p.plan_id;
EXEC sys.sp_query_store_force_plan @query_id = @query_id, @plan_id = @plan_id;
DROP INDEX IX_Orders_CustomerID ON dbo.Orders;
EXEC dbo.GetCustomerOrders @CustomerID = 503;
GO
-- Read the event
SELECT x.e.value('@timestamp', 'datetime2(0)')                         AS event_time_utc,
       x.e.value('(data[@name="query_id"]/value)[1]', 'bigint')        AS query_id,
       x.e.value('(data[@name="plan_id"]/value)[1]', 'bigint')         AS plan_id,
       x.e.value('(data[@name="error_number"]/value)[1]', 'int')       AS error_number,
       x.e.value('(data[@name="message"]/value)[1]', 'nvarchar(400)')  AS message
FROM (SELECT CAST(t.target_data AS xml) AS d
      FROM sys.dm_xe_session_targets AS t
      JOIN sys.dm_xe_sessions AS s ON s.address = t.event_session_address
      WHERE s.name = N'QS_Forcing_Failed') AS r
CROSS APPLY r.d.nodes('RingBufferTarget/event') AS x(e);
GO
-- Clean up: index back, unforce, stop and drop the session
CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);
DECLARE @query_id bigint, @plan_id bigint;
SELECT @query_id = query_id, @plan_id = plan_id FROM sys.query_store_plan WHERE is_forced_plan = 1;
IF @query_id IS NOT NULL EXEC sys.sp_query_store_unforce_plan @query_id = @query_id, @plan_id = @plan_id;
DROP EVENT SESSION QS_Forcing_Failed ON SERVER;
GO
