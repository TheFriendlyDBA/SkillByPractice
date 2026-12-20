/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 2: put the filter column in the index.
Adding Status as an INCLUDE column lets the filtered index answer TEST 3b on its own:
no key lookups. Most filtered indexes should carry their filter columns.
Trade-off: a slightly bigger index (here: one short column on 1,000 rows, nothing).
Note: this fixes the lookups, NOT the parameter problem from TEST 1 and 2 (that needs Solution 1).
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE FilteredIndexDemo;
GO

-- 7a. Rebuild the filtered index with Status added as an INCLUDE column
CREATE INDEX IX_Orders_Open
    ON dbo.Orders (OrderDate)
    INCLUDE (CustomerID, Amount, Status)
    WHERE Status = 'Open'
    WITH (DROP_EXISTING = ON);
GO

SET STATISTICS IO, TIME ON;
GO

-- 7b. TEST 3b again: the Status column in the result
SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount, o.Status
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.Status = 'Open'
ORDER BY o.OrderDate;
GO
