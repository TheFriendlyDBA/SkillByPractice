/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  "Give every customer a score from 1 to 10 by number of orders. 1 = best. Equal groups."
SYMPTOMS: two customers with the same number of orders get different scores.
2a. Ten customers, three groups: customers 4, 5 and 6 all have 60 orders.
2b. The real table: the groups are equal in size.
2c. How many different scores does one order count get?
2d. How many customers share their order count with somebody in another group?
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Ten customers, three groups
DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (CustomerID int PRIMARY KEY, OrderCount int);
INSERT #Sample VALUES (1, 95), (2, 80), (3, 72), (4, 60), (5, 60), (6, 60), (7, 41), (8, 30), (9, 12), (10, 9);
GO
SELECT CustomerID, OrderCount, NTILE(3) OVER (ORDER BY OrderCount DESC) AS Score
FROM #Sample
ORDER BY OrderCount DESC, CustomerID;
GO

-- 2b. All customers, ten groups
DROP TABLE IF EXISTS #Scores;
SELECT CustomerID, OrderCount, NTILE(10) OVER (ORDER BY OrderCount DESC) AS Score
INTO #Scores
FROM dbo.CustomerOrders;

SELECT Score, COUNT(*) AS Customers, MIN(OrderCount) AS Fewest, MAX(OrderCount) AS Most
FROM #Scores
GROUP BY Score
ORDER BY Score;
GO

-- 2c. The same order count, more than one score
SELECT OrderCount, COUNT(*) AS Customers, MIN(Score) AS BestScore, MAX(Score) AS WorstScore
FROM #Scores
GROUP BY OrderCount
HAVING MIN(Score) < MAX(Score)
ORDER BY OrderCount DESC;
GO

-- 2d. Customers whose order count was split
SELECT SUM(Customers) AS CustomersInASplitCount
FROM (SELECT COUNT(*) AS Customers
      FROM #Scores GROUP BY OrderCount HAVING MIN(Score) < MAX(Score)) AS s;
GO
