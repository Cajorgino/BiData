USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_dw_FactSale
AS
BEGIN
    SET NOCOUNT ON;

    TRUNCATE TABLE dw.FactSale;

    ;WITH sales AS
    (
        SELECT
            t.LocationId,
            t.CustomerId,
            t.[Timestamp],
            t.ProductPos,
            t.ProductName,
            CAST(t.ProductValue AS DECIMAL(19,4)) AS ProductValue
        FROM stg.Transactions t
        WHERE t.Type = N'SALE'
          AND t.ProductName IS NOT NULL
          AND t.ProductValue IS NOT NULL
    ),
    ranked AS
    (
        SELECT
            s.*,
            ROW_NUMBER() OVER (
                PARTITION BY s.LocationId, s.CustomerId
                ORDER BY s.[Timestamp], s.ProductName, s.ProductValue
            ) AS SaleRankAtLocation
        FROM sales s
    )
    INSERT INTO dw.FactSale
    (
        DateKey, LocationKey, CustomerKey, ProductKey, PointOfSaleKey, UpsellPairKey,
        TransactionTimestamp, SaleAmount, ChargeType, IsInitialCharge,
        IsUpsellEligible, IsUpsellChosen, UpliftAmount, SaleRankAtLocation
    )
    SELECT
        CONVERT(INT, FORMAT(CAST(r.[Timestamp] AS DATE), 'yyyyMMdd')),
        dl.LocationKey,
        dc.CustomerKey,
        dp.ProductKey,
        dpos.PointOfSaleKey,
        dp.UpsellPairKey,
        r.[Timestamp],
        r.ProductValue,
        CASE WHEN r.SaleRankAtLocation = 1 THEN N'INITIAL' ELSE N'RECHARGE' END,
        CASE WHEN r.SaleRankAtLocation = 1 THEN 1 ELSE 0 END,
        CASE WHEN dp.IsUpsellEligible = 1 OR dp.IsUpsellProduct = 1 THEN 1 ELSE 0 END,
        dp.IsUpsellProduct,
        CASE WHEN dp.IsUpsellProduct = 1 THEN ISNULL(up.UpliftAmount, 0) ELSE 0 END,
        r.SaleRankAtLocation
    FROM ranked r
    INNER JOIN dw.DimLocation dl ON dl.LocationId = r.LocationId
    INNER JOIN dw.DimCustomer dc ON dc.CustomerId = r.CustomerId
    INNER JOIN dw.DimProduct dp ON dp.ProductName = r.ProductName
    INNER JOIN dw.DimPointOfSale dpos ON dpos.PointOfSaleName = r.ProductPos
    LEFT JOIN dw.DimUpsellPair up ON up.UpsellPairKey = dp.UpsellPairKey;
END;
GO
