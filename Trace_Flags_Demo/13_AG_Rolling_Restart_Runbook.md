# TEST 5 (part 2): rolling restart of AG01 so -T12606 takes effect

Author: The Friendly DBA
Purpose: LEARNING ONLY. Lab only. Needs the owner's go: step 4 fails AG01 over.

State before (lab run 2026-12-20 13:24): `SQLArg3 = -T12606` on VM01 (registry script 08) and VM03 (SMO script 09).
`DBCC TRACESTATUS (12606, -1)` = 0 on both. `DBCC TRACEON (12606, -1)` does not work for this flag.

| Step | Where | What | Check |
|---|---|---|---|
| 1 | VM03 (primary) | AG01 healthy, both replicas SYNCHRONIZED | `sys.dm_hadr_database_replica_states` |
| 2 | VM01 (secondary) | Restart the SQL Server service (Configuration Manager > Restart). The primary stays up; no failover. | 12606 Global = 1 on VM01 |
| 3 | VM03 | Wait until VM01 is SYNCHRONIZED again | same DMV |
| 4 | VM01 | Planned manual failover: `ALTER AVAILABILITY GROUP AG01 FAILOVER;` (run on the target, VM01) | VM01 = PRIMARY |
| 5 | VM03 (now secondary) | Restart the SQL Server service | 12606 Global = 1 on VM03 |
| 6 | VM03 | Wait for SYNCHRONIZED, fail back: `ALTER AVAILABILITY GROUP AG01 FAILOVER;` on VM03 | VM03 = PRIMARY again |
| 7 | both | `04_Check_Trace_Flags.sql` | verdict "OK: on now and after a restart" on both |
| 8 | | `12_TEST5_AG_After_Restart.sql` | Query Store captures queries from VM01 |

Failover cluster instance (not in this lab): change the startup parameter on the **active node while SQL Server is online**;
"The registry update of the startup options on the other node will occur upon the next failover" (Microsoft Learn).

## Lab run 2026-12-20 (owner's go)
VM01 restarted 13:36:35 -> failover to VM01 -> VM03 restarted 13:38:42 -> failback. 12606 = 1 / 1 / 0 on both; check script OK on both. Each failover took 5.0 s.
