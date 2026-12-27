/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE ANSWER: the border of the fastest 10% for each carrier.
On the 1 million row table. Change the PARTITION BY to Carrier, and the fraction from 3/4 to 1/10.
The second query checks the answer with PERCENTILE_DISC.
*****************************************************************************************/

USE SalesLab;
GO

WITH Numbered AS
(
    SELECT Carrier, DeliveryMinutes,
           ROW_NUMBER() OVER (PARTITION BY Carrier ORDER BY DeliveryMinutes) AS rn,
           COUNT(*)     OVER (PARTITION BY Carrier)                          AS cnt
    FROM dbo.DeliveriesSmall
)
SELECT Carrier, MIN(DeliveryMinutes) AS Fastest10EndsAt
FROM Numbered
WHERE rn * 10.0 >= cnt
GROUP BY Carrier
ORDER BY Carrier;
GO

SELECT DISTINCT Carrier,
       PERCENTILE_DISC(0.1) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY Carrier) AS Fastest10EndsAt
FROM dbo.DeliveriesSmall
ORDER BY Carrier;
GO
