/*****************************************************************************************
SCENARIO 3: CAST/CONVERT to VARCHAR WITHOUT length silently defaults to VARCHAR(30)

Requires: 01_Setup_Database.sql has been run at least once first.
Self-contained otherwise -- safe to run this file on its own, any number of times.
*****************************************************************************************/

USE VarcharLengthDemo;
GO

IF OBJECT_ID('dbo.LongTextDemo', 'U') IS NOT NULL DROP TABLE dbo.LongTextDemo;
GO

CREATE TABLE LongTextDemo
(
    ID INT IDENTITY PRIMARY KEY,
    LongValue VARCHAR(100)
);
GO

INSERT INTO LongTextDemo (LongValue) VALUES
('THIS_IS_A_VERY_LONG_STRING_VALUE_THAT_IS_LONGER_THAN_THIRTY_CHARACTERS'),
('ANOTHER_LONG_STRING_VALUE_USED_FOR_CAST_DEMO_PURPOSES');
GO

SELECT * FROM LongTextDemo;
GO

-------------------------------------------------------------------------------------------
-- PROBLEM: CAST/CONVERT(... AS VARCHAR), no length, silently truncates at 30 characters.
-- CAST and CONVERT are different syntax for the same conversion, so both hit the same
-- default -- worth showing side by side so nobody assumes CONVERT is somehow safer.
-------------------------------------------------------------------------------------------

PRINT 'Casting/converting without length (defaults to VARCHAR(30)); both lengths read 30:';

SELECT
    LongValue,
    CAST(LongValue AS VARCHAR)      AS CastResult,      -- Truncated at 30 chars
    CONVERT(VARCHAR, LongValue)     AS ConvertResult,    -- Truncated at 30 chars
    LEN(LongValue)                  AS OriginalLength,
    LEN(CAST(LongValue AS VARCHAR))  AS CastLength,
    LEN(CONVERT(VARCHAR, LongValue)) AS ConvertLength
FROM LongTextDemo;
GO

-- @SearchValue is declared once and used by BOTH comparisons below -- keeping this in one
-- batch (no GO in between) is what keeps it in scope for both the broken and fixed query.
DECLARE @SearchValue VARCHAR(100) =
    'THIS_IS_A_VERY_LONG_STRING_VALUE_THAT_IS_LONGER_THAN_THIRTY_CHARACTERS';

PRINT 'Comparison using broken CAST -- expected 1 row, returns NO rows (30-char truncation never equals the full 73-char value):';
SELECT *
FROM LongTextDemo
WHERE CAST(LongValue AS VARCHAR) = @SearchValue;
GO

-------------------------------------------------------------------------------------------
-- SOLUTION: always give CAST/CONVERT an explicit length
-------------------------------------------------------------------------------------------

PRINT 'Casting WITH explicit length (correct behavior); CastLength now matches OriginalLength:';
SELECT
    LongValue,
    CAST(LongValue AS VARCHAR(100)) AS CastResult,
    LEN(CAST(LongValue AS VARCHAR(100))) AS CastLength
FROM LongTextDemo;
GO

DECLARE @SearchValue VARCHAR(100) =
    'THIS_IS_A_VERY_LONG_STRING_VALUE_THAT_IS_LONGER_THAN_THIRTY_CHARACTERS';

PRINT 'Comparison after fixing CAST -- returns exactly 1 matching row:';
SELECT *
FROM LongTextDemo
WHERE CAST(LongValue AS VARCHAR(100)) = @SearchValue;
GO
