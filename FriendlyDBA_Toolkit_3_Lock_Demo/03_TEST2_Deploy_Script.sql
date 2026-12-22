/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: A DEPLOY SCRIPT, NOT COMMITTED (run this in its own query window)
Problem:  a release script creates a new table and a temp table inside one transaction,
          then stops before its COMMIT. Lock queries that call OBJECT_NAME() now hang.
Requires: ToolkitShop (01).
*****************************************************************************************/
USE ToolkitShop;
GO
BEGIN TRAN;
CREATE TABLE dbo.ProductReviews (
    ReviewId   int IDENTITY PRIMARY KEY,
    ProductId  int NOT NULL,
    Stars      tinyint NOT NULL,
    ReviewText nvarchar(400) NULL);
SELECT TOP (1000) OrderId, CustomerId
INTO #ReviewBatch
FROM dbo.Orders
ORDER BY OrderId DESC;
-- ...no COMMIT. ROLLBACK here is the fix.
