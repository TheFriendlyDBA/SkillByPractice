/*****************************************************************************************
SCENARIO 2: Table-valued function parameter declared WITHOUT length breaks a LIKE filter

Requires: 01_Setup_Database.sql has been run at least once first.
Self-contained otherwise -- safe to run this file on its own, any number of times.
*****************************************************************************************/

USE VarcharLengthDemo;
GO

IF OBJECT_ID('dbo.elara_customer_byname_wrong', 'IF') IS NOT NULL DROP FUNCTION dbo.elara_customer_byname_wrong;
GO
IF OBJECT_ID('dbo.elara_customer_byname_correct', 'IF') IS NOT NULL DROP FUNCTION dbo.elara_customer_byname_correct;
GO
IF OBJECT_ID('dbo.Customer', 'U') IS NOT NULL DROP TABLE dbo.Customer;
GO

CREATE TABLE Customer
(
    ID            INT PRIMARY KEY,
    ParentID      INT NULL,
    CustomerName  VARCHAR(100)
);
GO

INSERT INTO Customer (ID, ParentID, CustomerName) VALUES
(1, NULL, 'Karl'),
(2, NULL, 'Karen'),
(3, NULL, 'Mark'),
(4, NULL, 'Kara'),
(5, NULL, 'Jake');
GO

SELECT * FROM Customer;
GO

-------------------------------------------------------------------------------------------
-- PROBLEM: @pName VARCHAR (no length) silently becomes VARCHAR(1)
-------------------------------------------------------------------------------------------

CREATE FUNCTION dbo.elara_customer_byname_wrong(@pName VARCHAR)
RETURNS TABLE
AS
RETURN
(
    SELECT ID, ParentID, CustomerName
    FROM Customer
    WHERE CustomerName LIKE @pName
);
GO

-- @pName is VARCHAR(1), so the 5-character pattern '%Kar%' silently truncates to
-- just '%' on assignment -- which matches every row, not just the ones containing "Kar".
PRINT 'Calling broken function with ''%Kar%'' (expected 3 rows: Karl, Karen, Kara).';
PRINT 'Actually returns ALL 5 rows, because @pName truncated down to just ''%'':';
SELECT *
FROM dbo.elara_customer_byname_wrong('%Kar%');
GO

DROP FUNCTION dbo.elara_customer_byname_wrong;
GO

-------------------------------------------------------------------------------------------
-- SOLUTION: always give the function parameter an explicit length
-------------------------------------------------------------------------------------------

CREATE FUNCTION dbo.elara_customer_byname_correct(@pName VARCHAR(100))
RETURNS TABLE
AS
RETURN
(
    SELECT ID, ParentID, CustomerName
    FROM Customer
    WHERE CustomerName LIKE @pName
);
GO

PRINT 'Calling fixed function (returns only the 3 matching rows: Karl, Karen, Kara):';
SELECT *
FROM dbo.elara_customer_byname_correct('%Kar%');
GO
