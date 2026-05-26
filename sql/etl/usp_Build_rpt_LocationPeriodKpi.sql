USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_rpt_LocationPeriodKpi
    @PeriodGrain CHAR(1)  -- D | W | M
AS
BEGIN
    SET NOCOUNT ON;
    SET DATEFIRST 1;

    IF @PeriodGrain NOT IN (N'D', N'W', N'M')
    BEGIN
        RAISERROR(N'@PeriodGrain must be D, W, or M.', 16, 1);
        RETURN;
    END;

    DELETE FROM rpt.FactLocationPeriodKpi WHERE PeriodGrain = @PeriodGrain;

    /* Map each activity row to period start */
    ;WITH activity AS
    (
        SELECT f.LocationKey, f.CustomerKey, f.DateKey, N'SALE' AS Src
        FROM dw.FactSale f
        UNION ALL
        SELECT f.LocationKey, f.CustomerKey, f.DateKey, N'PLAY' AS Src
        FROM dw.FactPlay f
    ),
    activity_period AS
    (
        SELECT
            a.LocationKey,
            a.CustomerKey,
            a.DateKey,
            a.Src,
            CASE @PeriodGrain
                WHEN N'D' THEN d.CalendarDate
                WHEN N'W' THEN d.WeekStartDate
                WHEN N'M' THEN d.MonthStartDate
            END AS PeriodStartDate
        FROM activity a
        INNER JOIN dw.DimDate d ON d.DateKey = a.DateKey
    ),
    visit_period AS
    (
        SELECT
            c.LocationKey,
            c.CustomerKey,
            c.DateKey,
            CASE @PeriodGrain
                WHEN N'D' THEN d.CalendarDate
                WHEN N'W' THEN d.WeekStartDate
                WHEN N'M' THEN d.MonthStartDate
            END AS PeriodStartDate
        FROM dw.FactCustomerLocationDaily c
        INNER JOIN dw.DimDate d ON d.DateKey = c.DateKey
        WHERE c.VisitFlag = 1
    ),
    consecutive AS
    (
        SELECT DISTINCT
            v1.LocationKey,
            v1.CustomerKey,
            CASE @PeriodGrain
                WHEN N'D' THEN d1.CalendarDate
                WHEN N'W' THEN d1.WeekStartDate
                WHEN N'M' THEN d1.MonthStartDate
            END AS PeriodStartDate
        FROM visit_period v1
        INNER JOIN dw.DimDate d1 ON d1.DateKey = v1.DateKey
        INNER JOIN dw.DimDate d2 ON d2.CalendarDate = DATEADD(DAY, 1, d1.CalendarDate)
        INNER JOIN visit_period v2
            ON v2.LocationKey = v1.LocationKey
           AND v2.CustomerKey = v1.CustomerKey
           AND v2.DateKey = d2.DateKey
    ),
    sale_metrics AS
    (
        SELECT
            fs.LocationKey,
            CASE @PeriodGrain
                WHEN N'D' THEN d.CalendarDate
                WHEN N'W' THEN d.WeekStartDate
                WHEN N'M' THEN d.MonthStartDate
            END AS PeriodStartDate,
            SUM(fs.SaleAmount) AS TotalSpend,
            SUM(CASE WHEN fs.ChargeType = N'INITIAL' THEN fs.SaleAmount ELSE 0 END) AS TotalInitialChargeSpend,
            SUM(CASE WHEN fs.ChargeType = N'RECHARGE' THEN fs.SaleAmount ELSE 0 END) AS TotalRechargeSpend,
            SUM(CASE WHEN fs.ChargeType = N'RECHARGE' THEN 1 ELSE 0 END) AS RechargeSaleCount,
            COUNT(DISTINCT fs.CustomerKey) AS CustomersWithSale,
            COUNT(DISTINCT CASE WHEN fs.ChargeType = N'RECHARGE' THEN fs.CustomerKey END) AS CustomersWithRecharge,
            COUNT(DISTINCT CASE WHEN fs.ChargeType = N'INITIAL' THEN fs.CustomerKey END) AS CustomersWithInitialInPeriod
        FROM dw.FactSale fs
        INNER JOIN dw.DimDate d ON d.DateKey = fs.DateKey
        GROUP BY fs.LocationKey,
            CASE @PeriodGrain
                WHEN N'D' THEN d.CalendarDate
                WHEN N'W' THEN d.WeekStartDate
                WHEN N'M' THEN d.MonthStartDate
            END
    ),
    play_metrics AS
    (
        SELECT
            fp.LocationKey,
            CASE @PeriodGrain
                WHEN N'D' THEN d.CalendarDate
                WHEN N'W' THEN d.WeekStartDate
                WHEN N'M' THEN d.MonthStartDate
            END AS PeriodStartDate,
            COUNT_BIG(*) AS TotalPlays,
            COUNT(DISTINCT fp.CustomerKey) AS CustomersWithPlay,
            COUNT(DISTINCT fp.GameKey) AS ActiveGames,
            COUNT(DISTINCT fp.MachineKey) AS ActiveMachines
        FROM dw.FactPlay fp
        INNER JOIN dw.DimDate d ON d.DateKey = fp.DateKey
        GROUP BY fp.LocationKey,
            CASE @PeriodGrain
                WHEN N'D' THEN d.CalendarDate
                WHEN N'W' THEN d.WeekStartDate
                WHEN N'M' THEN d.MonthStartDate
            END
    ),
    customer_period AS
    (
        SELECT DISTINCT LocationKey, CustomerKey, PeriodStartDate
        FROM activity_period
    ),
    unique_customers AS
    (
        SELECT LocationKey, PeriodStartDate, COUNT(*) AS UniqueCustomers
        FROM customer_period
        GROUP BY LocationKey, PeriodStartDate
    ),
    returning AS
    (
        SELECT LocationKey, PeriodStartDate, COUNT(*) AS ReturningCustomers
        FROM consecutive
        GROUP BY LocationKey, PeriodStartDate
    ),
    periods AS
    (
        SELECT DISTINCT LocationKey, PeriodStartDate FROM activity_period
    )
    INSERT INTO rpt.FactLocationPeriodKpi
    (
        LocationKey, PeriodGrain, PeriodStartDate,
        UniqueCustomers, TotalPlays, AvgPlaysPerCustomer,
        TotalSpend, AvgSpendPerCustomer,
        TotalInitialChargeSpend, AvgInitialChargeSpendPerCustomer,
        TotalRechargeSpend, AvgRechargeSpendPerCustomer, AvgRechargeSpendPerSale,
        RechargeRate, ReturningCustomerRate,
        ActiveGames, ActiveMachines,
        CustomersWithSale, CustomersWithPlay, CustomersWithRecharge,
        CustomersWithInitialInPeriod, ReturningCustomers, RechargeSaleCount
    )
    SELECT
        p.LocationKey,
        @PeriodGrain,
        p.PeriodStartDate,
        ISNULL(uc.UniqueCustomers, 0),
        ISNULL(pm.TotalPlays, 0),
        CASE WHEN ISNULL(pm.CustomersWithPlay, 0) = 0 THEN NULL
             ELSE CAST(pm.TotalPlays AS DECIMAL(19,6)) / pm.CustomersWithPlay END,
        ISNULL(sm.TotalSpend, 0),
        CASE WHEN ISNULL(sm.CustomersWithSale, 0) = 0 THEN NULL
             ELSE sm.TotalSpend / sm.CustomersWithSale END,
        ISNULL(sm.TotalInitialChargeSpend, 0),
        CASE WHEN ISNULL(sm.CustomersWithInitialInPeriod, 0) = 0 THEN NULL
             ELSE sm.TotalInitialChargeSpend / sm.CustomersWithInitialInPeriod END,
        ISNULL(sm.TotalRechargeSpend, 0),
        CASE WHEN ISNULL(sm.CustomersWithRecharge, 0) = 0 THEN NULL
             ELSE sm.TotalRechargeSpend / sm.CustomersWithRecharge END,
        CASE WHEN ISNULL(sm.RechargeSaleCount, 0) = 0 THEN NULL
             ELSE sm.TotalRechargeSpend / sm.RechargeSaleCount END,
        CASE WHEN ISNULL(sm.CustomersWithSale, 0) = 0 THEN NULL
             ELSE CAST(sm.CustomersWithRecharge AS DECIMAL(19,6)) / sm.CustomersWithSale END,
        CASE WHEN ISNULL(uc.UniqueCustomers, 0) = 0 THEN NULL
             ELSE CAST(ISNULL(r.ReturningCustomers, 0) AS DECIMAL(19,6)) / uc.UniqueCustomers END,
        ISNULL(pm.ActiveGames, 0),
        ISNULL(pm.ActiveMachines, 0),
        ISNULL(sm.CustomersWithSale, 0),
        ISNULL(pm.CustomersWithPlay, 0),
        ISNULL(sm.CustomersWithRecharge, 0),
        ISNULL(sm.CustomersWithInitialInPeriod, 0),
        ISNULL(r.ReturningCustomers, 0),
        ISNULL(sm.RechargeSaleCount, 0)
    FROM periods p
    LEFT JOIN unique_customers uc
        ON uc.LocationKey = p.LocationKey AND uc.PeriodStartDate = p.PeriodStartDate
    LEFT JOIN sale_metrics sm
        ON sm.LocationKey = p.LocationKey AND sm.PeriodStartDate = p.PeriodStartDate
    LEFT JOIN play_metrics pm
        ON pm.LocationKey = p.LocationKey AND pm.PeriodStartDate = p.PeriodStartDate
    LEFT JOIN returning r
        ON r.LocationKey = p.LocationKey AND r.PeriodStartDate = p.PeriodStartDate;
END;
GO
