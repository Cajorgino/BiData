/*
    Master deploy script — run in sqlcmd or SSMS against master, then ArcadeAnalytics.
    Example:
      sqlcmd -S localhost -E -i sql\00_CreateDatabase.sql
      sqlcmd -S localhost -E -d ArcadeAnalytics -i sql\99_DeployAll.sql
*/
:r 01_CreateSchemas.sql
:r 02_stg_Tables.sql
:r 03_dw_Dimensions.sql
:r 04_dw_Facts.sql
:r 05_rpt_Tables.sql
:r 06_dw_Indexes.sql
:r 07_rpt_Indexes.sql
:r 08_dw_Seed_DimUpsellPair.sql
:r etl\usp_Build_dw_DimDate.sql
:r etl\usp_Build_dw_Dimensions.sql
:r etl\usp_Build_dw_FactSale.sql
:r etl\usp_Build_dw_FactPlay.sql
:r etl\usp_Build_dw_FactCustomerLocationDaily.sql
:r etl\usp_Build_rpt_LocationDailyMetrics.sql
:r etl\usp_Build_rpt_LocationPeriodKpi.sql
:r etl\usp_Build_rpt_UpsellDaily.sql
:r etl\usp_Refresh_rpt_ReportingLayer.sql
:r etl\usp_RunFullPipeline.sql
:r etl\usp_Load_stg_FromBulk.sql
GO
