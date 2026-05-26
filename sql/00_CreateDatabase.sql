/*
    Arcade Analytics — database bootstrap
    Run as sysadmin or adjust paths / edition features (CCI requires Enterprise/Developer or >= SQL 2016 SP1 Standard with limitations).
*/
IF DB_ID(N'ArcadeAnalytics') IS NULL
BEGIN
    CREATE DATABASE ArcadeAnalytics;
END;
GO

USE ArcadeAnalytics;
GO

ALTER DATABASE ArcadeAnalytics SET RECOVERY SIMPLE;
GO
