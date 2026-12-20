/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TRADE-OFF: the spool's index was free and thrown away. A real index is kept, and paid for.
  - Space: it is stored on disk and in memory, next to the table.
  - Writes: every INSERT, DELETE, and UPDATE of its columns now changes two indexes, not one.
Worth it when the query runs often (or must be fast). For a query that runs once a month,
maybe live with the spool. Check the index is not a near copy of one you already have.
Run 06_Fix_Create_The_Index.sql first.
*****************************************************************************************/

USE SpoolDemo;
GO

-- 7a. The cost in space: the table (clustered index) vs the new index
SELECT i.name                                          AS index_name,
       ps.row_count,
       ps.used_page_count                              AS pages,
       CAST(ps.used_page_count / 128.0 AS decimal(9,1)) AS size_mb
FROM sys.dm_db_partition_stats AS ps
JOIN sys.indexes AS i ON i.object_id = ps.object_id AND i.index_id = ps.index_id
WHERE ps.object_id = OBJECT_ID('dbo.Orders');
GO

-- 7b. The cost on writes: insert 10,000 new orders, and count the rows written per index
SELECT index_id, leaf_insert_count
INTO #before
FROM sys.dm_db_index_operational_stats(DB_ID(), OBJECT_ID('dbo.Orders'), NULL, NULL);

INSERT dbo.Orders (OrderID, CustomerID, OrderDate, Amount, Status)
SELECT TOP (10000)
       1000000 + ROW_NUMBER() OVER (ORDER BY (SELECT NULL)),
       ABS(CHECKSUM(NEWID())) % 50000 + 1,
       SYSDATETIME(),
       19.99,
       'Open'
FROM sys.all_objects a CROSS JOIN sys.all_objects b;

SELECT i.name                                      AS index_name,
       os.leaf_insert_count - b.leaf_insert_count  AS rows_inserted
FROM sys.dm_db_index_operational_stats(DB_ID(), OBJECT_ID('dbo.Orders'), NULL, NULL) AS os
JOIN #before AS b ON b.index_id = os.index_id
JOIN sys.indexes AS i ON i.object_id = OBJECT_ID('dbo.Orders') AND i.index_id = os.index_id;

DROP TABLE #before;
GO
