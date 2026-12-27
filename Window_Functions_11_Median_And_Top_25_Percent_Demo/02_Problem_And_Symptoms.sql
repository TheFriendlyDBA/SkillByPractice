/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  "How long does a typical delivery take, and where do the slowest 25% start?" Per store.
SYMPTOMS: the average gives a number that almost no customer sees.
2a. Nine rows to see the idea: one very late order moves the average of store 1.
2b. The same on 20 million deliveries: the average, and how many orders are faster than it.
2c. Where the deliveries really are: a few very late ones pull the average up.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (OrderID int PRIMARY KEY, StoreID int, DeliveryMinutes int);
INSERT #Sample VALUES
(1, 1, 300), (2, 1, 420), (3, 1, 480), (4, 1, 600), (5, 1, 9000),
(6, 2, 240), (7, 2, 360), (8, 2, 500), (9, 2, 700);
GO

-- 2a. Store 1 has one order that took 9000 minutes
SELECT * FROM #Sample ORDER BY StoreID, DeliveryMinutes;

SELECT StoreID, AVG(1.0 * DeliveryMinutes) AS AverageMinutes
FROM #Sample
GROUP BY StoreID;
GO
DROP TABLE #Sample;
GO

-- 2b. How many deliveries are faster than the "average" delivery?
SELECT a.AverageMinutes,
       COUNT(*)                                                     AS Deliveries,
       SUM(CASE WHEN d.DeliveryMinutes < a.AverageMinutes THEN 1 ELSE 0 END) AS FasterThanAverage,
       100.0 * SUM(CASE WHEN d.DeliveryMinutes < a.AverageMinutes THEN 1 ELSE 0 END) / COUNT(*) AS PercentFaster
FROM dbo.Deliveries AS d
CROSS JOIN (SELECT AVG(1.0 * DeliveryMinutes) AS AverageMinutes FROM dbo.Deliveries) AS a
GROUP BY a.AverageMinutes;
GO

-- 2c. Count the deliveries by how long they took, and the share of all minutes they used
SELECT g.Took, COUNT(*) AS Deliveries,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS decimal(5,1)) AS PercentOfDeliveries,
       CAST(100.0 * SUM(1.0 * d.DeliveryMinutes) / SUM(SUM(1.0 * d.DeliveryMinutes)) OVER () AS decimal(5,1)) AS PercentOfMinutes
FROM dbo.Deliveries AS d
CROSS APPLY (SELECT CASE WHEN DeliveryMinutes < 1440  THEN '1. under 1 day'
                         WHEN DeliveryMinutes < 2880  THEN '2. 1 to 2 days'
                         WHEN DeliveryMinutes < 10080 THEN '3. 2 to 7 days'
                         ELSE '4. over 7 days' END AS Took) AS g
GROUP BY g.Took
ORDER BY g.Took;
GO
