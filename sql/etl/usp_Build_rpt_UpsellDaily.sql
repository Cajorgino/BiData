USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_rpt_UpsellDaily
AS
BEGIN
    SET NOCOUNT ON;

    TRUNCATE TABLE rpt.FactUpsellDaily;

    ;WITH sale_flags AS
    (
        SELECT
            fs.LocationKey,
            fs.DateKey,
            fs.CustomerKey,
            fs.SaleAmount,
            fs.ChargeType,
            fs.IsUpsellChosen,
            fs.IsUpsellEligible,
            fs.UpliftAmount,
            pos.PointOfSaleName
        FROM dw.FactSale fs
        INNER JOIN dw.DimPointOfSale pos ON pos.PointOfSaleKey = fs.PointOfSaleKey
    ),
    daily_sales AS
    (
        SELECT
            LocationKey,
            DateKey,
            SUM(CASE WHEN IsUpsellChosen = 0 THEN SaleAmount ELSE 0 END) AS NonUpsellSpend,
            SUM(CASE WHEN IsUpsellChosen = 1 THEN SaleAmount ELSE 0 END) AS UpsellSpend,
            SUM(UpliftAmount) AS TotalUplift,
            SUM(CASE WHEN IsUpsellEligible = 1 OR IsUpsellChosen = 1 THEN 1 ELSE 0 END) AS EligibleSaleCount,
            SUM(CASE WHEN IsUpsellChosen = 1 THEN 1 ELSE 0 END) AS UpsellChosenSaleCount,
            SUM(CASE WHEN (IsUpsellEligible = 1 OR IsUpsellChosen = 1) AND PointOfSaleName = N'Teller' THEN 1 ELSE 0 END) AS EligibleTellerSaleCount,
            SUM(CASE WHEN IsUpsellChosen = 1 AND PointOfSaleName = N'Teller' THEN 1 ELSE 0 END) AS UpsellTellerSaleCount,
            SUM(CASE WHEN (IsUpsellEligible = 1 OR IsUpsellChosen = 1) AND PointOfSaleName = N'Kiosk' THEN 1 ELSE 0 END) AS EligibleKioskSaleCount,
            SUM(CASE WHEN IsUpsellChosen = 1 AND PointOfSaleName = N'Kiosk' THEN 1 ELSE 0 END) AS UpsellKioskSaleCount,
            SUM(CASE WHEN PointOfSaleName = N'Teller' THEN UpliftAmount ELSE 0 END) AS TellerUplift,
            SUM(CASE WHEN PointOfSaleName = N'Kiosk' THEN UpliftAmount ELSE 0 END) AS KioskUplift,
            COUNT(DISTINCT CustomerKey) AS CustomersWithSale
        FROM sale_flags
        GROUP BY LocationKey, DateKey
    ),
    customer_day AS
    (
        SELECT
            LocationKey,
            DateKey,
            CustomerKey,
            MAX(CASE WHEN IsUpsellChosen = 1 THEN 1 ELSE 0 END) AS HasUpsell,
            MAX(CASE WHEN IsUpsellChosen = 1 AND PointOfSaleName = N'Teller' THEN 1 ELSE 0 END) AS HasTellerUpsell,
            MAX(CASE WHEN IsUpsellChosen = 1 AND PointOfSaleName = N'Kiosk' THEN 1 ELSE 0 END) AS HasKioskUpsell,
            SUM(SaleAmount) AS CustomerSpend,
            SUM(CASE WHEN IsUpsellChosen = 0 THEN SaleAmount ELSE 0 END) AS NonUpsellSpend,
            SUM(CASE WHEN IsUpsellChosen = 1 THEN SaleAmount ELSE 0 END) AS UpsellSpend,
            SUM(CASE WHEN ChargeType = N'INITIAL' AND IsUpsellChosen = 0 THEN SaleAmount ELSE 0 END) AS NonUpsellInitialSpend,
            SUM(CASE WHEN ChargeType = N'INITIAL' AND IsUpsellChosen = 1 THEN SaleAmount ELSE 0 END) AS UpsellInitialSpend,
            SUM(CASE WHEN ChargeType = N'RECHARGE' AND IsUpsellChosen = 0 THEN SaleAmount ELSE 0 END) AS NonUpsellRechargeSpend,
            SUM(CASE WHEN ChargeType = N'RECHARGE' AND IsUpsellChosen = 1 THEN SaleAmount ELSE 0 END) AS UpsellRechargeSpend
        FROM sale_flags
        GROUP BY LocationKey, DateKey, CustomerKey
    ),
    customer_agg AS
    (
        SELECT
            LocationKey,
            DateKey,
            SUM(CASE WHEN HasUpsell = 1 THEN 1 ELSE 0 END) AS CustomersWithUpsell,
            SUM(CASE WHEN HasUpsell = 0 THEN 1 ELSE 0 END) AS CustomersNonUpsellOnly,
            SUM(CASE WHEN HasUpsell = 1 THEN 1 ELSE 0 END) AS CustomersUpsell,
            SUM(CASE WHEN HasUpsell = 0 THEN CustomerSpend ELSE 0 END) AS NonUpsellCustomerSpend,
            SUM(CASE WHEN HasUpsell = 1 THEN CustomerSpend ELSE 0 END) AS UpsellCustomerSpend,
            SUM(NonUpsellInitialSpend) AS NonUpsellInitialSpend,
            SUM(UpsellInitialSpend) AS UpsellInitialSpend,
            SUM(NonUpsellRechargeSpend) AS NonUpsellRechargeSpend,
            SUM(UpsellRechargeSpend) AS UpsellRechargeSpend,
            SUM(HasTellerUpsell) AS TellerUpsellCustomerCount,
            SUM(HasKioskUpsell) AS KioskUpsellCustomerCount
        FROM customer_day
        GROUP BY LocationKey, DateKey
    )
    INSERT INTO rpt.FactUpsellDaily
    (
        LocationKey, DateKey,
        NonUpsellSpend, UpsellSpend, TotalUplift,
        EligibleSaleCount, UpsellChosenSaleCount,
        EligibleTellerSaleCount, UpsellTellerSaleCount,
        EligibleKioskSaleCount, UpsellKioskSaleCount,
        TellerUplift, KioskUplift,
        CustomersWithSale, CustomersWithUpsell,
        CustomersNonUpsellOnly, CustomersUpsell,
        NonUpsellCustomerSpend, UpsellCustomerSpend,
        NonUpsellInitialSpend, UpsellInitialSpend,
        NonUpsellRechargeSpend, UpsellRechargeSpend,
        TellerUpsellCustomerCount, KioskUpsellCustomerCount
    )
    SELECT
        ds.LocationKey,
        ds.DateKey,
        ds.NonUpsellSpend,
        ds.UpsellSpend,
        ds.TotalUplift,
        ds.EligibleSaleCount,
        ds.UpsellChosenSaleCount,
        ds.EligibleTellerSaleCount,
        ds.UpsellTellerSaleCount,
        ds.EligibleKioskSaleCount,
        ds.UpsellKioskSaleCount,
        ds.TellerUplift,
        ds.KioskUplift,
        ds.CustomersWithSale,
        ISNULL(ca.CustomersWithUpsell, 0),
        ISNULL(ca.CustomersNonUpsellOnly, 0),
        ISNULL(ca.CustomersUpsell, 0),
        ISNULL(ca.NonUpsellCustomerSpend, 0),
        ISNULL(ca.UpsellCustomerSpend, 0),
        ISNULL(ca.NonUpsellInitialSpend, 0),
        ISNULL(ca.UpsellInitialSpend, 0),
        ISNULL(ca.NonUpsellRechargeSpend, 0),
        ISNULL(ca.UpsellRechargeSpend, 0),
        ISNULL(ca.TellerUpsellCustomerCount, 0),
        ISNULL(ca.KioskUpsellCustomerCount, 0)
    FROM daily_sales ds
    LEFT JOIN customer_agg ca
        ON ca.LocationKey = ds.LocationKey AND ca.DateKey = ds.DateKey;
END;
GO
