USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_rpt_LocationDailyMetrics
AS
BEGIN
    SET NOCOUNT ON;

    TRUNCATE TABLE rpt.FactLocationDailyMetrics;

    ;WITH plays AS
    (
        SELECT LocationKey, DateKey,
               COUNT_BIG(*) AS TotalPlays,
               COUNT(DISTINCT GameKey) AS ActiveGameCount,
               COUNT(DISTINCT MachineKey) AS ActiveMachineCount
        FROM dw.FactPlay
        GROUP BY LocationKey, DateKey
    ),
    sales AS
    (
        SELECT LocationKey, DateKey,
               SUM(SaleAmount) AS TotalSpend,
               SUM(CASE WHEN ChargeType = N'INITIAL' THEN SaleAmount ELSE 0 END) AS TotalInitialSpend,
               SUM(CASE WHEN ChargeType = N'RECHARGE' THEN SaleAmount ELSE 0 END) AS TotalRechargeSpend,
               SUM(CASE WHEN ChargeType = N'RECHARGE' THEN 1 ELSE 0 END) AS RechargeSaleCount
        FROM dw.FactSale
        GROUP BY LocationKey, DateKey
    ),
    keys AS
    (
        SELECT LocationKey, DateKey FROM plays
        UNION
        SELECT LocationKey, DateKey FROM sales
    )
    INSERT INTO rpt.FactLocationDailyMetrics
    (
        LocationKey, DateKey, TotalPlays, TotalSpend, TotalInitialSpend,
        TotalRechargeSpend, RechargeSaleCount, ActiveGameCount, ActiveMachineCount
    )
    SELECT
        k.LocationKey,
        k.DateKey,
        ISNULL(p.TotalPlays, 0),
        ISNULL(s.TotalSpend, 0),
        ISNULL(s.TotalInitialSpend, 0),
        ISNULL(s.TotalRechargeSpend, 0),
        ISNULL(s.RechargeSaleCount, 0),
        ISNULL(p.ActiveGameCount, 0),
        ISNULL(p.ActiveMachineCount, 0)
    FROM keys k
    LEFT JOIN plays p ON p.LocationKey = k.LocationKey AND p.DateKey = k.DateKey
    LEFT JOIN sales s ON s.LocationKey = k.LocationKey AND s.DateKey = k.DateKey;
END;
GO
