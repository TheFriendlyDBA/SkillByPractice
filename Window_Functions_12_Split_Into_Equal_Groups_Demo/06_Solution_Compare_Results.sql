/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: decide what "equal" means, then pick the function.
6a. TEST 1 and TEST 2 give the same score to every customer here (950,000 divides by 10).
6b. TEST 3: no order count has two scores.
6c. RANK with whole numbers: the same idea as PERCENT_RANK, no decimals and no score 11.
*****************************************************************************************/

USE SalesLab;
GO

DECLARE @Rows bigint = (SELECT COUNT_BIG(*) FROM dbo.CustomerOrders);
DROP TABLE IF EXISTS #All;
SELECT CustomerID, OrderCount,
       NTILE(10) OVER (ORDER BY OrderCount DESC, CustomerID) AS NtileScore,
       (ROW_NUMBER() OVER (ORDER BY OrderCount DESC, CustomerID) - 1) * 10 / @Rows + 1 AS RowNumberScore,
       CASE WHEN PERCENT_RANK() OVER (ORDER BY OrderCount DESC) = 1 THEN 10
            ELSE CAST(FLOOR(PERCENT_RANK() OVER (ORDER BY OrderCount DESC) * 10) AS int) + 1 END AS PercentRankScore,
       (RANK() OVER (ORDER BY OrderCount DESC) - 1) * 10 / @Rows + 1 AS RankScore
INTO #All
FROM dbo.CustomerOrders;
GO

-- 6a and 6c. Rows where two methods disagree
SELECT SUM(CASE WHEN NtileScore <> RowNumberScore THEN 1 ELSE 0 END) AS Ntile_vs_RowNumber,
       SUM(CASE WHEN PercentRankScore <> RankScore THEN 1 ELSE 0 END) AS PercentRank_vs_Rank
FROM #All;

-- 6b. Order counts that have more than one score
SELECT (SELECT COUNT(*) FROM (SELECT OrderCount FROM #All GROUP BY OrderCount
                              HAVING MIN(NtileScore) < MAX(NtileScore)) AS a) AS Split_Ntile,
       (SELECT COUNT(*) FROM (SELECT OrderCount FROM #All GROUP BY OrderCount
                              HAVING MIN(PercentRankScore) < MAX(PercentRankScore)) AS b) AS Split_PercentRank,
       (SELECT COUNT(*) FROM (SELECT OrderCount FROM #All GROUP BY OrderCount
                              HAVING MIN(RankScore) < MAX(RankScore)) AS c) AS Split_Rank;
GO
