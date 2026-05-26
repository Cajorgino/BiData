USE ArcadeAnalytics;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'rpt.FactLocationPeriodKpi') AND name = N'IX_rpt_FactLocationPeriodKpi_Period'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_rpt_FactLocationPeriodKpi_Period
        ON rpt.FactLocationPeriodKpi (PeriodGrain, PeriodStartDate, LocationKey);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'rpt.FactUpsellDaily') AND name = N'IX_rpt_FactUpsellDaily_Date'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_rpt_FactUpsellDaily_Date
        ON rpt.FactUpsellDaily (DateKey, LocationKey);
END;
GO
