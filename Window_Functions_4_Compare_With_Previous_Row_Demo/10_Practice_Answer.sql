/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE ANSWER: orders of 2025 with more than twice the amount of the order before.
The filter on the date stays outside, or the first order of 2025 has nothing to compare with.
10a. Right. 10b. The date filter inside: how many orders are lost?
*****************************************************************************************/

USE SalesLab;
GO

-- 10a. LAG first, then both filters outside. 10b. The date filter inside
WITH FilterOutside AS
(
    SELECT OrderDate, Amount,
           LAG(Amount) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevAmount
    FROM dbo.Orders1M
),
FilterInside AS
(
    SELECT Amount,
           LAG(Amount) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevAmount
    FROM dbo.Orders1M
    WHERE OrderDate >= '2025-01-01'
)
SELECT (SELECT COUNT(*) FROM FilterOutside
        WHERE OrderDate >= '2025-01-01' AND Amount > 2 * PrevAmount) AS Orders_Right,
       (SELECT COUNT(*) FROM FilterInside
        WHERE Amount > 2 * PrevAmount)                               AS Orders_FilterInside;
GO
