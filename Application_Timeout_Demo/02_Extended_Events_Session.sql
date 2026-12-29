/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Records every query that a client cancelled in our database.
  attention           = the client told SQL Server to stop
  rpc_completed       = procedure calls and parameterized queries (most applications)
  sql_batch_completed = plain text batches
IntelliSense in SSMS cancels its own queries all the time, so we leave it out.
*****************************************************************************************/
CREATE EVENT SESSION FriendlyDBA_Timeouts ON SERVER

ADD EVENT sqlserver.attention
( ACTION (sqlserver.session_id, sqlserver.client_app_name, sqlserver.client_hostname, package0.event_sequence)
  WHERE sqlserver.database_name = N'TimeoutDemo'
    AND NOT sqlserver.like_i_sql_unicode_string(sqlserver.client_app_name, N'%IntelliSense%') ),

ADD EVENT sqlserver.rpc_completed
( ACTION (sqlserver.session_id, sqlserver.client_app_name, sqlserver.client_hostname, package0.event_sequence)
  WHERE sqlserver.database_name = N'TimeoutDemo'
    AND NOT sqlserver.like_i_sql_unicode_string(sqlserver.client_app_name, N'%IntelliSense%') ),

ADD EVENT sqlserver.sql_batch_completed
( ACTION (sqlserver.session_id, sqlserver.client_app_name, sqlserver.client_hostname, package0.event_sequence)
  WHERE sqlserver.database_name = N'TimeoutDemo'
    AND NOT sqlserver.like_i_sql_unicode_string(sqlserver.client_app_name, N'%IntelliSense%') )

ADD TARGET package0.ring_buffer
WITH (MAX_DISPATCH_LATENCY = 1 SECONDS);
GO
ALTER EVENT SESSION FriendlyDBA_Timeouts ON SERVER STATE = START;
GO
