USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_dw_Dimensions
AS
BEGIN
    SET NOCOUNT ON;

    /* Location */
    TRUNCATE TABLE dw.DimLocation;
    INSERT INTO dw.DimLocation (LocationId, LocationName)
    SELECT LocationId, LocationName FROM stg.Locations;

    /* Customer */
    TRUNCATE TABLE dw.DimCustomer;
    INSERT INTO dw.DimCustomer (CustomerId)
    SELECT DISTINCT CustomerId FROM stg.Transactions;

    /* Product */
    TRUNCATE TABLE dw.DimProduct;
    INSERT INTO dw.DimProduct
    (
        ProductName, IsUpsellEligible, IsUpsellProduct, BaseProductName, UpsellPairKey
    )
    SELECT
        p.ProductName,
        CASE WHEN up.BaseProductName IS NOT NULL OR up2.UpsellProductName IS NOT NULL THEN 1 ELSE 0 END,
        CASE WHEN up2.UpsellProductName IS NOT NULL THEN 1 ELSE 0 END,
        COALESCE(up.BaseProductName, up2.BaseProductName),
        COALESCE(up.UpsellPairKey, up2.UpsellPairKey)
    FROM
    (
        SELECT DISTINCT ProductName
        FROM stg.Transactions
        WHERE Type = N'SALE' AND ProductName IS NOT NULL
    ) p
    LEFT JOIN dw.DimUpsellPair up ON p.ProductName = up.BaseProductName
    LEFT JOIN dw.DimUpsellPair up2 ON p.ProductName = up2.UpsellProductName;

    /* Game */
    TRUNCATE TABLE dw.DimGame;
    INSERT INTO dw.DimGame (GameId, GameName)
    SELECT DISTINCT
        COALESCE(GameId, -1),
        COALESCE(NULLIF(LTRIM(RTRIM(GameName)), N''), N'Unknown')
    FROM stg.Transactions
    WHERE Type = N'PLAY';

    IF NOT EXISTS (SELECT 1 FROM dw.DimGame WHERE GameId = -1)
        INSERT INTO dw.DimGame (GameId, GameName) VALUES (-1, N'Unknown');

    /* Machine (scoped to location) */
    TRUNCATE TABLE dw.DimMachine;
    INSERT INTO dw.DimMachine (MachineId, LocationKey)
    SELECT DISTINCT
        COALESCE(t.MachineId, -1),
        dl.LocationKey
    FROM stg.Transactions t
    INNER JOIN dw.DimLocation dl ON dl.LocationId = t.LocationId
    WHERE t.Type = N'PLAY';
END;
GO
