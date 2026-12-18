/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: fix the real cause, parameter sniffing on skewed data. ARITHABORT is only the
reason the app and SSMS got different plans. Turning it ON in the app is not a fix: the
next recompile can sniff a small carrier again and the app is slow again.

OPTION (RECOMPILE) builds a plan for each call's actual carrier. It costs a small compile
on every call, which is fine for a report that runs a few times a minute.
*****************************************************************************************/

USE ShippingDemo;
GO

ALTER PROCEDURE dbo.usp_GetShipmentsByCarrier
    @CarrierID INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT s.DestinationState,
           COUNT(*)            AS Shipments,
           SUM(s.ShippingCost) AS TotalCost,
           MAX(s.ShipDate)     AS LastShipDate
    FROM dbo.Shipments AS s
    WHERE s.CarrierID = @CarrierID
    GROUP BY s.DestinationState
    ORDER BY s.DestinationState
    OPTION (RECOMPILE);
END
GO
-- ALTER PROCEDURE also removes both old plans from the plan cache.
-- Now run the app again (02_The_App.ps1): carrier 150 and carrier 1 are both fast.
-- In Query Store the changed statement text is a new query ID; its plan is the fast one.
