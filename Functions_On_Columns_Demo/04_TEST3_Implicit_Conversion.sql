/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: the hidden function, implicit conversion.
Problem:  Email is varchar, but the app sends an nvarchar parameter (many drivers and
          ORMs do this by default). SQL Server converts the COLUMN to nvarchar for every
          row: a function on the column you never wrote.
Symptoms: Index Scan, high reads, and a yellow warning on the SELECT operator:
          "CONVERT_IMPLICIT ... may affect SeekPlan".
Solution: send the parameter with the column's data type (varchar(100)).
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SargDemo;
GO
SET STATISTICS IO ON;
GO

-- 3a. What the app sends: an nvarchar parameter
EXEC sys.sp_executesql
    N'SELECT CustomerID, Email FROM dbo.Customers WHERE Email = @Email;',
    N'@Email nvarchar(100)',
    @Email = N'zoe.104@example.com';
GO

-- 3b. The same call with the column's own type
EXEC sys.sp_executesql
    N'SELECT CustomerID, Email FROM dbo.Customers WHERE Email = @Email;',
    N'@Email varchar(100)',
    @Email = 'zoe.104@example.com';
GO
