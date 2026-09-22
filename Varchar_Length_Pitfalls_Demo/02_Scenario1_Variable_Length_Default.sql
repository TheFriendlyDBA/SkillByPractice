/*****************************************************************************************
SCENARIO 1: Local VARCHAR variable declared WITHOUT length causes a WHERE clause to fail

Requires: 01_Setup_Database.sql has been run at least once first.
Self-contained otherwise -- safe to run this file on its own, any number of times.
*****************************************************************************************/

USE VarcharLengthDemo;
GO

IF OBJECT_ID('dbo.MyTable', 'U') IS NOT NULL DROP TABLE dbo.MyTable;
GO

CREATE TABLE MyTable
(
    MyId        VARCHAR(50),
    SomeData    VARCHAR(50)
);
GO

INSERT INTO MyTable (MyId, SomeData) VALUES
('ABCDEF', 'Row 1 - This row should match'),
('XYZ123', 'Row 2'),
('ABCD12', 'Row 3');
GO

SELECT * FROM MyTable;
GO

-------------------------------------------------------------------------------------------
-- PROBLEM: DECLARE @v VARCHAR (no length) silently becomes VARCHAR(1)
-------------------------------------------------------------------------------------------

-- DECLARE and usage stay in the SAME batch -- a GO here would drop @MyVarchar out of
-- scope before the WHERE clause runs, and the query below would fail to compile at all.
DECLARE @MyVarchar VARCHAR = 'ABCDEF';   -- Becomes only 'A'

PRINT 'Variable declared WITHOUT length (expected ABCDEF, actual value below):';
SELECT @MyVarchar AS ActualVariableValue;

PRINT 'Expected 1 row (ABCDEF); this returns ZERO rows because @MyVarchar is really ''A'':';
SELECT *
FROM MyTable
WHERE MyId = @MyVarchar;
GO

-------------------------------------------------------------------------------------------
-- SOLUTION: always give the variable an explicit length
-------------------------------------------------------------------------------------------

DECLARE @MyVarcharFixed VARCHAR(10) = 'ABCDEF';

PRINT 'Variable declared WITH length:';
SELECT @MyVarcharFixed AS CorrectVariableValue;

PRINT 'Returns exactly 1 row (Row 1):';
SELECT *
FROM MyTable
WHERE MyId = @MyVarcharFixed;
GO
