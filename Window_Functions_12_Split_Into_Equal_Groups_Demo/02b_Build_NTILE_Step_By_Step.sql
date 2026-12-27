/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD IT PART BY PART, on the same 10 customers as file 02.
Already know NTILE? Skip to file 03.
Step 1. Look at the rows.
Step 2. NTILE(3): deal the ordered rows into 3 groups. 10 does not divide by 3: the first group gets the extra row.
Step 3. The tiebreaker: the split is still there, but now it is the same on every run.
Step 4. The same idea with ROW_NUMBER: number the rows, then divide.
Step 5. RANK gives equal values the same number, so they land in the same group.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (CustomerID int PRIMARY KEY, OrderCount int);
INSERT #Sample VALUES (1, 95), (2, 80), (3, 72), (4, 60), (5, 60), (6, 60), (7, 41), (8, 30), (9, 12), (10, 9);
GO

-- Step 1. Ten customers. Customers 4, 5 and 6 are equal.
SELECT *
FROM #Sample
ORDER BY OrderCount DESC;
GO

-- Step 2. Three groups: 4, 3 and 3 rows
SELECT CustomerID, OrderCount,
       NTILE(3) OVER (ORDER BY OrderCount DESC) AS Score
FROM #Sample;
GO

-- Step 3. CustomerID decides between equal customers
SELECT CustomerID, OrderCount,
       NTILE(3) OVER (ORDER BY OrderCount DESC, CustomerID) AS Score
FROM #Sample;
GO

-- Step 4. Number the rows, then divide
SELECT CustomerID, OrderCount,
       ROW_NUMBER() OVER (ORDER BY OrderCount DESC, CustomerID) AS rn,
       (ROW_NUMBER() OVER (ORDER BY OrderCount DESC, CustomerID) - 1) * 3 / COUNT(*) OVER () + 1 AS Score
FROM #Sample;
GO

-- Step 5. RANK: customers 4, 5 and 6 are all number 4, so they stay together
SELECT CustomerID, OrderCount,
       RANK() OVER (ORDER BY OrderCount DESC) AS rnk,
       (RANK() OVER (ORDER BY OrderCount DESC) - 1) * 3 / COUNT(*) OVER () + 1 AS Score
FROM #Sample;
GO
DROP TABLE #Sample;
GO
