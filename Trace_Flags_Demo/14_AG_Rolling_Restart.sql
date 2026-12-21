/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 5 (part 2): rolling restart of AG01 so -T12606 takes effect on both replicas (13_AG_Rolling_Restart_Runbook.md).
Lab: VM03 = primary, VM01 = readable secondary, synchronous commit, SQL Server 2022.
FAILS THE AG OVER TWICE (about 5 seconds each). Restart each SQL Server in SQL Server Configuration Manager.

restart VM01 -> PART A (window 1: VM01) -> PART B (VM01) -> restart VM03 -> PART C (window 2: VM03)
*****************************************************************************************/

/* ===== PART A (window 1: VM01, after its restart) ===== */
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACESTATUS (12606, -1);          -- Global = 1 now
-- Wait for every database to be SYNCHRONIZED before you fail over
SELECT DB_NAME(database_id) AS db, synchronization_state_desc
FROM sys.dm_hadr_database_replica_states WHERE is_local = 1;
GO

/* ===== PART B (window 1: VM01) ===== */
-- Planned manual failover: run it on the TARGET (the synchronized secondary). VM01 becomes the primary.
ALTER AVAILABILITY GROUP AG01 FAILOVER;
GO
SELECT ar.replica_server_name, rs.role_desc, rs.synchronization_health_desc
FROM sys.dm_hadr_availability_replica_states AS rs
JOIN sys.availability_replicas AS ar ON ar.replica_id = rs.replica_id;
GO

/* ===== PART C (window 2: VM03, after its restart) ===== */
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACESTATUS (12606, -1);          -- Global = 1 here too
SELECT DB_NAME(database_id) AS db, synchronization_state_desc
FROM sys.dm_hadr_database_replica_states WHERE is_local = 1;
GO
-- Fail back: VM03 is the primary again
ALTER AVAILABILITY GROUP AG01 FAILOVER;
GO
SELECT ar.replica_server_name, rs.role_desc, rs.synchronization_health_desc
FROM sys.dm_hadr_availability_replica_states AS rs
JOIN sys.availability_replicas AS ar ON ar.replica_id = rs.replica_id;
GO
