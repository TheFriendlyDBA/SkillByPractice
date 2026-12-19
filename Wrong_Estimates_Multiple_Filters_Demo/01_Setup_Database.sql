/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the EstimateDemo database used by every file in this folder.
Safe to re-run: it drops and recreates the database.

Data:
  dbo.Customers  1,000,000 customers in 100 Canadian cities, 10,000 per city (1% each).
                 Every city sits in exactly one province, and has one area code,
                 so the three columns are related (correlated):
                   City = 'Halifax'  ->  always Province = 'NS' and AreaCode = '902'
                 Province 'NS' = 3 cities (3%).  Area code '902' = NS + PE = 4 cities (4%).
Index: one on City. Statistics (full scan) on City, Province and AreaCode, one column each.
Feedback features (SQL Server 2017+) are turned off so every run behaves like the first run,
and MAXDOP is 1 so plans are simple to read.
Takes about 30-60 seconds.
*****************************************************************************************/

USE master;
GO

IF DB_ID('EstimateDemo') IS NOT NULL
BEGIN
    ALTER DATABASE EstimateDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE EstimateDemo;
END
GO

CREATE DATABASE EstimateDemo;
GO
ALTER DATABASE EstimateDemo SET RECOVERY SIMPLE;
GO
ALTER DATABASE EstimateDemo SET QUERY_STORE = ON
(
    OPERATION_MODE = READ_WRITE,
    QUERY_CAPTURE_MODE = ALL,
    INTERVAL_LENGTH_MINUTES = 1,
    DATA_FLUSH_INTERVAL_SECONDS = 60
);
GO

USE EstimateDemo;
GO

-- Newer versions can learn from a bad run and change the next one.
-- Turned off here so the demo shows what the optimizer does on its own, every time.
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_ON_ROWSTORE = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK = OFF;
-- One thread keeps the plans simple to read
ALTER DATABASE SCOPED CONFIGURATION SET MAXDOP = 1;
GO

CREATE TABLE dbo.Cities
(
    CityID   int         NOT NULL PRIMARY KEY,
    City     varchar(40) NOT NULL,
    Province char(2)     NOT NULL,
    AreaCode char(3)     NOT NULL
);

INSERT dbo.Cities (CityID, City, Province, AreaCode)
SELECT ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v.City, v.Province,
       CASE v.Province WHEN 'ON' THEN '416' WHEN 'QC' THEN '514' WHEN 'BC' THEN '604'
                       WHEN 'AB' THEN '403' WHEN 'MB' THEN '204' WHEN 'SK' THEN '306'
                       WHEN 'NS' THEN '902' WHEN 'PE' THEN '902' WHEN 'NB' THEN '506'
                       ELSE '709' END
FROM (VALUES
 ('Toronto','ON'),('Ottawa','ON'),('Mississauga','ON'),('Brampton','ON'),('Hamilton','ON'),
 ('London','ON'),('Markham','ON'),('Vaughan','ON'),('Kitchener','ON'),('Windsor','ON'),
 ('Richmond Hill','ON'),('Oakville','ON'),('Burlington','ON'),('Oshawa','ON'),('Barrie','ON'),
 ('St. Catharines','ON'),('Cambridge','ON'),('Kingston','ON'),('Whitby','ON'),('Guelph','ON'),
 ('Ajax','ON'),('Thunder Bay','ON'),('Waterloo','ON'),('Chatham','ON'),('Pickering','ON'),
 ('Niagara Falls','ON'),('Newmarket','ON'),('Peterborough','ON'),('Sudbury','ON'),('Brantford','ON'),
 ('Sarnia','ON'),('Milton','ON'),('Caledon','ON'),('Halton Hills','ON'),('Belleville','ON'),
 ('Welland','ON'),('North Bay','ON'),('Cornwall','ON'),
 ('Montreal','QC'),('Quebec City','QC'),('Laval','QC'),('Gatineau','QC'),('Longueuil','QC'),
 ('Sherbrooke','QC'),('Saguenay','QC'),('Levis','QC'),('Trois-Rivieres','QC'),('Terrebonne','QC'),
 ('Saint-Jean','QC'),('Repentigny','QC'),('Brossard','QC'),('Drummondville','QC'),('Saint-Jerome','QC'),
 ('Granby','QC'),('Blainville','QC'),('Saint-Hyacinthe','QC'),('Shawinigan','QC'),('Dollard','QC'),
 ('Rimouski','QC'),('Victoriaville','QC'),
 ('Vancouver','BC'),('Surrey','BC'),('Burnaby','BC'),('Richmond','BC'),('Abbotsford','BC'),
 ('Coquitlam','BC'),('Kelowna','BC'),('Langley','BC'),('Saanich','BC'),('Delta','BC'),
 ('Kamloops','BC'),('Nanaimo','BC'),('Victoria','BC'),('Chilliwack','BC'),
 ('Calgary','AB'),('Edmonton','AB'),('Red Deer','AB'),('Lethbridge','AB'),('St. Albert','AB'),
 ('Medicine Hat','AB'),('Grande Prairie','AB'),('Airdrie','AB'),('Spruce Grove','AB'),('Leduc','AB'),
 ('Okotoks','AB'),('Cochrane','AB'),
 ('Winnipeg','MB'),('Brandon','MB'),('Steinbach','MB'),('Thompson','MB'),
 ('Saskatoon','SK'),('Regina','SK'),('Prince Albert','SK'),
 ('Halifax','NS'),('Sydney','NS'),('Truro','NS'),
 ('Moncton','NB'),('Saint John','NB'),
 ('St. John''s','NL'),
 ('Charlottetown','PE')
) v (City, Province);
GO

CREATE TABLE dbo.Customers
(
    CustomerID int         NOT NULL CONSTRAINT PK_Customers PRIMARY KEY CLUSTERED,
    FullName   varchar(60) NOT NULL,
    Email      varchar(80) NOT NULL,
    City       varchar(40) NOT NULL,
    Province   char(2)     NOT NULL,
    AreaCode   char(3)     NOT NULL,
    SignupDate date        NOT NULL,
    Notes      char(300)   NOT NULL DEFAULT ''   -- makes each row wide, like a real table
);
GO

-- 1,000,000 customers, 10,000 in each city
WITH n AS
(
    SELECT TOP (1000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
    FROM sys.all_objects a CROSS JOIN sys.all_objects b CROSS JOIN sys.all_objects c
)
INSERT dbo.Customers WITH (TABLOCK) (CustomerID, FullName, Email, City, Province, AreaCode, SignupDate, Notes)
SELECT n.i,
       'Customer ' + CAST(n.i AS varchar(10)),
       'customer' + CAST(n.i AS varchar(10)) + '@example.com',
       c.City, c.Province, c.AreaCode,
       DATEADD(DAY, ABS(CHECKSUM(NEWID())) % 3650, '2016-12-01'),
       'Customer notes'
FROM n
JOIN dbo.Cities c ON c.CityID = (n.i - 1) % 100 + 1;
GO

CREATE INDEX IX_Customers_City ON dbo.Customers (City);
CREATE STATISTICS st_Province ON dbo.Customers (Province) WITH FULLSCAN;
CREATE STATISTICS st_AreaCode ON dbo.Customers (AreaCode) WITH FULLSCAN;
UPDATE STATISTICS dbo.Customers IX_Customers_City WITH FULLSCAN;
GO

SELECT COUNT(*) AS Customers,
       SUM(CASE WHEN City = 'Halifax' THEN 1 ELSE 0 END) AS Halifax,
       SUM(CASE WHEN Province = 'NS' THEN 1 ELSE 0 END) AS NovaScotia,
       SUM(CASE WHEN AreaCode = '902' THEN 1 ELSE 0 END) AS AreaCode902
FROM dbo.Customers;
GO

-- Start the demo with an empty plan cache for this database only
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
