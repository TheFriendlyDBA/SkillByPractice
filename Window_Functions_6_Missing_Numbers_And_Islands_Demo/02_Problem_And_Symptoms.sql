/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

One NULL. That is all it takes for the "missing numbers" report to say: nothing is missing.

PROBLEM:  "Which invoice numbers are missing?" An auditor asks. Every number needs an answer.
SYMPTOMS: the report is empty, with no error, although numbers are missing.
2a. Ten rows to see the idea.
2b. NOT IN finds the missing numbers.
2c. One draft invoice without a number: the same query returns nothing.
2d. NOT EXISTS is not disturbed by the NULL.
2e. The same mistake on 20 million invoices.
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Ten invoices. Missing: 4, 7, 8, 13, 14
CREATE TABLE #Sample (InvoiceNo int NULL);
INSERT #Sample VALUES (1), (2), (3), (5), (6), (9), (10), (11), (12), (15);

SELECT * FROM #Sample ORDER BY InvoiceNo;
GO

-- 2b. Correct, for now
SELECT n FROM dbo.Numbers
WHERE n <= 15
  AND n NOT IN (SELECT InvoiceNo FROM #Sample);
GO

-- 2c. One draft without a number, and the report is empty
INSERT #Sample VALUES (NULL);

SELECT n FROM dbo.Numbers
WHERE n <= 15
  AND n NOT IN (SELECT InvoiceNo FROM #Sample);
GO

-- 2d. NOT EXISTS gives the right answer again
SELECT n FROM dbo.Numbers
WHERE n <= 15
  AND NOT EXISTS (SELECT 1 FROM #Sample AS s WHERE s.InvoiceNo = n);
GO
DROP TABLE #Sample;
GO

SET STATISTICS TIME ON;
GO
-- 2e. The real table: 20 million invoices, one of them a draft
SELECT COUNT(*) AS MissingWithNotIn
FROM dbo.Numbers
WHERE n <= 19999900
  AND n NOT IN (SELECT InvoiceNo FROM dbo.Invoices);
GO

SELECT COUNT(*) AS MissingWithNotExists
FROM dbo.Numbers
WHERE n <= 19999900
  AND NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = n);
GO
SET STATISTICS TIME OFF;
GO
