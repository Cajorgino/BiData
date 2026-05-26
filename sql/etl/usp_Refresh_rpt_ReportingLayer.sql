USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Refresh_rpt_ReportingLayer
AS
BEGIN
    SET NOCOUNT ON;

    /* Report 1 dims */
    TRUNCATE TABLE rpt.DimLocation;
    INSERT INTO rpt.DimLocation (LocationKey, LocationId, LocationName)
    SELECT LocationKey, LocationId, LocationName FROM dw.DimLocation;

    TRUNCATE TABLE rpt.DimDate;
    INSERT INTO rpt.DimDate (DateKey, CalendarDate, WeekStartDate, MonthStartDate, PeriodGrain, PeriodStartDate, [Year], [Month])
    SELECT
        d.DateKey,
        d.CalendarDate,
        d.WeekStartDate,
        d.MonthStartDate,
        k.PeriodGrain,
        k.PeriodStartDate,
        d.[Year],
        d.[Month]
    FROM dw.DimDate d
    CROSS APPLY (VALUES
        (N'D', d.CalendarDate),
        (N'W', d.WeekStartDate),
        (N'M', d.MonthStartDate)
    ) k(PeriodGrain, PeriodStartDate);

    /* Island A / B dimensions (duplicate) */
    TRUNCATE TABLE rpt.DimLocation_A;
    INSERT INTO rpt.DimLocation_A SELECT * FROM rpt.DimLocation;

    TRUNCATE TABLE rpt.DimLocation_B;
    INSERT INTO rpt.DimLocation_B SELECT * FROM rpt.DimLocation;

    TRUNCATE TABLE rpt.DimDate_A;
    INSERT INTO rpt.DimDate_A (DateKey, CalendarDate, WeekStartDate, MonthStartDate, [Year], [Month])
    SELECT DateKey, CalendarDate, WeekStartDate, MonthStartDate, [Year], [Month]
    FROM dw.DimDate;

    TRUNCATE TABLE rpt.DimDate_B;
    INSERT INTO rpt.DimDate_B SELECT * FROM rpt.DimDate_A;

    /* Upsell facts duplicated for disconnected islands */
    TRUNCATE TABLE rpt.FactUpsellDaily_A;
    INSERT INTO rpt.FactUpsellDaily_A SELECT * FROM rpt.FactUpsellDaily;

    TRUNCATE TABLE rpt.FactUpsellDaily_B;
    INSERT INTO rpt.FactUpsellDaily_B SELECT * FROM rpt.FactUpsellDaily;

    TRUNCATE TABLE rpt.FactUpsellKpiByLocation_A;
    INSERT INTO rpt.FactUpsellKpiByLocation_A (LocationKey, DateKey)
    SELECT DISTINCT LocationKey, DateKey FROM rpt.FactUpsellDaily_A;

    TRUNCATE TABLE rpt.FactUpsellKpiByLocation_B;
    INSERT INTO rpt.FactUpsellKpiByLocation_B (LocationKey, DateKey)
    SELECT DISTINCT LocationKey, DateKey FROM rpt.FactUpsellDaily_B;
END;
GO
