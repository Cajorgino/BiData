USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_RunFullPipeline
AS
BEGIN
    SET NOCOUNT ON;
    SET DATEFIRST 1;

    DECLARE @Step NVARCHAR(200);
    DECLARE @Start DATETIME2(7) = SYSUTCDATETIME();

    SET @Step = N'Build DimDate';
    EXEC etl.usp_Build_dw_DimDate;

    SET @Step = N'Build Dimensions';
    EXEC etl.usp_Build_dw_Dimensions;

    SET @Step = N'Build FactSale';
    EXEC etl.usp_Build_dw_FactSale;

    SET @Step = N'Build FactPlay';
    EXEC etl.usp_Build_dw_FactPlay;

    SET @Step = N'Build FactCustomerLocationDaily';
    EXEC etl.usp_Build_dw_FactCustomerLocationDaily;

    SET @Step = N'Build LocationDailyMetrics';
    EXEC etl.usp_Build_rpt_LocationDailyMetrics;

    SET @Step = N'Build LocationPeriodKpi (D)';
    EXEC etl.usp_Build_rpt_LocationPeriodKpi @PeriodGrain = N'D';

    SET @Step = N'Build LocationPeriodKpi (W)';
    EXEC etl.usp_Build_rpt_LocationPeriodKpi @PeriodGrain = N'W';

    SET @Step = N'Build LocationPeriodKpi (M)';
    EXEC etl.usp_Build_rpt_LocationPeriodKpi @PeriodGrain = N'M';

    SET @Step = N'Build UpsellDaily';
    EXEC etl.usp_Build_rpt_UpsellDaily;

    SET @Step = N'Refresh Reporting Layer';
    EXEC etl.usp_Refresh_rpt_ReportingLayer;

    SELECT
        N'ArcadeAnalytics full pipeline completed.' AS [Message],
        DATEDIFF(SECOND, @Start, SYSUTCDATETIME()) AS ElapsedSeconds;
END;
GO
