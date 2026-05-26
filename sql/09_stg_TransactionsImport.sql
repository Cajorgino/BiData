USE ArcadeAnalytics;
GO

IF OBJECT_ID(N'stg.TransactionsImport', N'U') IS NULL
BEGIN
    CREATE TABLE stg.TransactionsImport
    (
        LocationId     INT            NOT NULL,
        CustomerId     BIGINT         NOT NULL,
        [Timestamp]    DATETIME2(7)   NOT NULL,
        [Type]         VARCHAR(20)    NOT NULL,
        GameName       VARCHAR(300)   NULL,
        GameId         INT            NULL,
        MachineId      INT            NULL,
        ProductPos     VARCHAR(300)   NULL,
        ProductName    VARCHAR(300)   NULL,
        ProductValue   FLOAT          NULL
    );
END;
GO
