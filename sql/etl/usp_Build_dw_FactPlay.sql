USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_dw_FactPlay
AS
BEGIN
    SET NOCOUNT ON;

    TRUNCATE TABLE dw.FactPlay;

    INSERT INTO dw.FactPlay
    (
        DateKey, LocationKey, CustomerKey, GameKey, MachineKey,
        TransactionTimestamp, PlayCount
    )
    SELECT
        CONVERT(INT, FORMAT(CAST(t.[Timestamp] AS DATE), 'yyyyMMdd')),
        dl.LocationKey,
        dc.CustomerKey,
        dg.GameKey,
        dm.MachineKey,
        t.[Timestamp],
        1
    FROM stg.Transactions t
    INNER JOIN dw.DimLocation dl ON dl.LocationId = t.LocationId
    INNER JOIN dw.DimCustomer dc ON dc.CustomerId = t.CustomerId
    INNER JOIN dw.DimGame dg ON dg.GameId = COALESCE(t.GameId, -1)
    INNER JOIN dw.DimMachine dm
        ON dm.MachineId = COALESCE(t.MachineId, -1)
       AND dm.LocationKey = dl.LocationKey
    WHERE t.Type = N'PLAY';
END;
GO
