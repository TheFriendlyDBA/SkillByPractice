/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE: give every COUNTRY its own ten scores, 1 = most orders. Equal customers must stay together.
Tables: dbo.CustomerOrders (CustomerID, OrderCount) and dbo.Customers (CustomerID, Country).
Try it first. Hint: which part of OVER starts again for every country?
Answer below. 10a. The scores. 10b. The common mistake: the count without PARTITION BY.
*****************************************************************************************/

USE SalesLab;
GO












-- 10a. The answer: the ranking AND the count start again for every country
SELECT Country, Score, COUNT(*) AS Customers, MIN(OrderCount) AS Fewest, MAX(OrderCount) AS Most
FROM (SELECT c.Country, o.OrderCount,
             (RANK() OVER (PARTITION BY c.Country ORDER BY o.OrderCount DESC) - 1) * 10
             / COUNT(*) OVER (PARTITION BY c.Country) + 1 AS Score
      FROM dbo.CustomerOrders AS o
      JOIN dbo.Customers      AS c ON c.CustomerID = o.CustomerID) AS x
GROUP BY Country, Score
ORDER BY Country, Score;
GO

-- 10b. The mistake: divided by all customers, not by the customers of the country
SELECT Country, MIN(Score) AS BestScore, MAX(Score) AS WorstScore
FROM (SELECT c.Country,
             (RANK() OVER (PARTITION BY c.Country ORDER BY o.OrderCount DESC) - 1) * 10
             / COUNT(*) OVER () + 1 AS Score
      FROM dbo.CustomerOrders AS o
      JOIN dbo.Customers      AS c ON c.CustomerID = o.CustomerID) AS x
GROUP BY Country
ORDER BY Country;
GO
