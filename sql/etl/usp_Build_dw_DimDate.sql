USE ArcadeAnalytics;
GO

CREATE OR ALTER PROCEDURE etl.usp_Build_dw_DimDate
AS
BEGIN
    SET NOCOUNT ON;
    SET DATEFIRST 1;

    DECLARE @MinDate DATE;
    DECLARE @MaxDate DATE;

    SELECT
        @MinDate = MIN(CAST([Timestamp] AS DATE)),
        @MaxDate = MAX(CAST([Timestamp] AS DATE))
    FROM stg.Transactions;

    IF @MinDate IS NULL
    BEGIN
        RAISERROR(N'stg.Transactions is empty. Load staging data first.', 16, 1);
        RETURN;
    END;

    SET @MinDate = DATEADD(DAY, -7, @MinDate);
    SET @MaxDate = DATEADD(DAY, 7, @MaxDate);

    TRUNCATE TABLE dw.DimDate;

    ;WITH n AS
    (
        SELECT 0 AS n
        UNION ALL
        SELECT n + 1 FROM n WHERE n < DATEDIFF(DAY, @MinDate, @MaxDate)
    ),
    d AS
    (
        SELECT DATEADD(DAY, n, @MinDate) AS CalendarDate FROM n
    )
    INSERT INTO dw.DimDate
    (
        DateKey, CalendarDate, [Year], [Quarter], [Month], MonthName,
        [DayOfMonth], DayOfWeek, DayName, ISOWeek, ISOYear,
        WeekStartDate, WeekEndDate, MonthStartDate, MonthEndDate
    )
    SELECT
        CONVERT(INT, FORMAT(d.CalendarDate, 'yyyyMMdd')) AS DateKey,
        d.CalendarDate,
        YEAR(d.CalendarDate),
        DATEPART(QUARTER, d.CalendarDate),
        MONTH(d.CalendarDate),
        DATENAME(MONTH, d.CalendarDate),
        DAY(d.CalendarDate),
        DATEPART(WEEKDAY, d.CalendarDate),
        DATENAME(WEEKDAY, d.CalendarDate),
        DATEPART(ISO_WEEK, d.CalendarDate),
        YEAR(DATEADD(DAY, 26 - DATEPART(ISO_WEEK, d.CalendarDate), d.CalendarDate)),
        DATEADD(DAY, 1 - DATEPART(WEEKDAY, d.CalendarDate), d.CalendarDate),
        DATEADD(DAY, 7 - DATEPART(WEEKDAY, d.CalendarDate), d.CalendarDate),
        DATEFROMPARTS(YEAR(d.CalendarDate), MONTH(d.CalendarDate), 1),
        EOMONTH(d.CalendarDate)
    FROM d
    OPTION (MAXRECURSION 32767);
END;
GO
