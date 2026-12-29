/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Find the statistics with the most changes, in every table of this database. It only reads.
The limit is for compatibility level 130 and higher.
*****************************************************************************************/
USE SupportDemo;
GO
SELECT OBJECT_NAME(s.object_id) AS table_name, s.name AS statistics_name,
       p.last_updated, p.rows, p.modification_counter,
       CONVERT(bigint, CASE WHEN p.rows <= 500 THEN 500
                            WHEN SQRT(1000.0 * p.rows) < 500 + 0.20 * p.rows THEN SQRT(1000.0 * p.rows)
                            ELSE 500 + 0.20 * p.rows END) AS auto_update_limit
FROM sys.stats AS s
JOIN sys.tables AS t ON t.object_id = s.object_id
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE p.modification_counter > 0
ORDER BY p.modification_counter DESC;
GO
