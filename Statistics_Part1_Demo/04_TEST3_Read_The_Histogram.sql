/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: read the histogram, predict the estimated rows, and check them in the plan.
*****************************************************************************************/
USE StatisticsDemo;
GO
CREATE STATISTICS ST_Quantity ON dbo.OrderLines (Quantity) WITH FULLSCAN;
GO
-- 3a. The histogram
DBCC SHOW_STATISTICS ('dbo.OrderLines', 'ST_Quantity') WITH HISTOGRAM;
GO
-- 3b. The end of a step: EQ_ROWS
SELECT LineID, Quantity FROM dbo.OrderLines WHERE Quantity = 20 OPTION (RECOMPILE);
GO
-- 3c. Inside a step: AVG_RANGE_ROWS
SELECT LineID, Quantity FROM dbo.OrderLines WHERE Quantity = 25 OPTION (RECOMPILE);
GO
-- 3d. A range: RANGE_ROWS + EQ_ROWS
SELECT LineID, Quantity FROM dbo.OrderLines WHERE Quantity BETWEEN 11 AND 20 OPTION (RECOMPILE);
GO
