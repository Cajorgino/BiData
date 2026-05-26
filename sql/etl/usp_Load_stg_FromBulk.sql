USE ArcadeAnalytics;
GO

/*
    Loads staging from pre-populated tables.
    For parquet import use scripts/load_parquet.py which bulk-inserts into stg.
*/
CREATE OR ALTER PROCEDURE etl.usp_Truncate_stg
AS
BEGIN
    SET NOCOUNT ON;
    TRUNCATE TABLE stg.Transactions;
    TRUNCATE TABLE stg.Locations;
END;
GO
