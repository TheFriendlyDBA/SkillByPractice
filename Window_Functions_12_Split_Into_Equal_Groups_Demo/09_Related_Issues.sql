/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. Uneven groups: 14 rows in 4 groups. NTILE puts the extra rows in the first groups, the division spreads them.
9b. Fewer rows than groups: 3 rows, NTILE(10) uses only scores 1 to 3.
9c. Sorting formatted text: '9' comes before '10' and '1,000' when the number is text.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. Group sizes
WITH n AS (SELECT i FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13),(14)) AS v(i)),
g AS (SELECT NTILE(4) OVER (ORDER BY i) AS NtileGroup,
             (ROW_NUMBER() OVER (ORDER BY i) - 1) * 4 / COUNT(*) OVER () + 1 AS MathsGroup
      FROM n)
SELECT s.GroupNo,
       (SELECT COUNT(*) FROM g WHERE NtileGroup = s.GroupNo) AS Ntile_Rows,
       (SELECT COUNT(*) FROM g WHERE MathsGroup = s.GroupNo) AS Maths_Rows
FROM (VALUES (1),(2),(3),(4)) AS s(GroupNo)
ORDER BY s.GroupNo;
GO

-- 9b. Three rows, ten groups
SELECT i, NTILE(10) OVER (ORDER BY i) AS Score
FROM (VALUES (1),(2),(3)) AS v(i);
GO

-- 9c. Text order against number order: the top ten customers
SELECT TOP (10) CustomerID, FORMAT(OrderCount, 'N0') AS Orders
FROM dbo.CustomerOrders
ORDER BY FORMAT(OrderCount, 'N0') DESC, CustomerID;

SELECT TOP (10) CustomerID, FORMAT(OrderCount, 'N0') AS Orders
FROM dbo.CustomerOrders
ORDER BY OrderCount DESC, CustomerID;
GO

-- The practice question is in file 10.
