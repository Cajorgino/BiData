USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_dw_FactCustomerLocationDaily
AS
BEGIN
    SET NOCOUNT ON;

    TRUNCATE TABLE dw.FactCustomerLocationDaily;

    ;WITH sale_daily AS
    (
        SELECT
            fs.LocationKey,
            fs.CustomerKey,
            fs.DateKey,
            SUM(fs.SaleAmount) AS DailySpend,
            SUM(CASE WHEN fs.ChargeType = N'INITIAL' THEN fs.SaleAmount ELSE 0 END) AS DailyInitialSpend,
            SUM(CASE WHEN fs.ChargeType = N'RECHARGE' THEN fs.SaleAmount ELSE 0 END) AS DailyRechargeSpend,
            MAX(CASE WHEN fs.ChargeType = N'RECHARGE' THEN 1 ELSE 0 END) AS HasRechargeSaleFlag,
            MAX(CASE WHEN fs.ChargeType = N'INITIAL' THEN 1 ELSE 0 END) AS HasInitialSaleFlag,
            MAX(CASE WHEN fs.IsUpsellChosen = 1 THEN 1 ELSE 0 END) AS HasUpsellSaleFlag
        FROM dw.FactSale fs
        GROUP BY fs.LocationKey, fs.CustomerKey, fs.DateKey
    ),
    play_daily AS
    (
        SELECT
            fp.LocationKey,
            fp.CustomerKey,
            fp.DateKey,
            1 AS HasPlayFlag
        FROM dw.FactPlay fp
        GROUP BY fp.LocationKey, fp.CustomerKey, fp.DateKey
    ),
    keys AS
    (
        SELECT LocationKey, CustomerKey, DateKey FROM sale_daily
        UNION
        SELECT LocationKey, CustomerKey, DateKey FROM play_daily
    )
    INSERT INTO dw.FactCustomerLocationDaily
    (
        LocationKey, CustomerKey, DateKey,
        VisitFlag, HasSaleFlag, HasPlayFlag,
        DailySpend, DailyInitialSpend, DailyRechargeSpend,
        HasRechargeSaleFlag, HasInitialSaleFlag, HasUpsellSaleFlag
    )
    SELECT
        k.LocationKey,
        k.CustomerKey,
        k.DateKey,
        1,
        CASE WHEN sd.LocationKey IS NOT NULL THEN 1 ELSE 0 END,
        CASE WHEN pd.LocationKey IS NOT NULL THEN 1 ELSE 0 END,
        ISNULL(sd.DailySpend, 0),
        ISNULL(sd.DailyInitialSpend, 0),
        ISNULL(sd.DailyRechargeSpend, 0),
        ISNULL(sd.HasRechargeSaleFlag, 0),
        ISNULL(sd.HasInitialSaleFlag, 0),
        ISNULL(sd.HasUpsellSaleFlag, 0)
    FROM keys k
    LEFT JOIN sale_daily sd
        ON sd.LocationKey = k.LocationKey AND sd.CustomerKey = k.CustomerKey AND sd.DateKey = k.DateKey
    LEFT JOIN play_daily pd
        ON pd.LocationKey = k.LocationKey AND pd.CustomerKey = k.CustomerKey AND pd.DateKey = k.DateKey;
END;
GO
