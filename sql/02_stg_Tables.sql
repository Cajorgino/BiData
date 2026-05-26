USE ArcadeAnalytics;
GO

IF OBJECT_ID(N'stg.Locations', N'U') IS NOT NULL DROP TABLE stg.Locations;
GO
CREATE TABLE stg.Locations
(
    LocationId   INT          NOT NULL,
    LocationName VARCHAR(300) NOT NULL,
    CONSTRAINT PK_stg_Locations PRIMARY KEY CLUSTERED (LocationId)
);
GO

IF OBJECT_ID(N'stg.Transactions', N'U') IS NOT NULL DROP TABLE stg.Transactions;
GO
CREATE TABLE stg.Transactions
(
    LocationId     INT            NOT NULL,
    CustomerId     BIGINT         NOT NULL,
    Timestamp      DATETIME2(7)   NOT NULL,
    Type           VARCHAR(20)    NOT NULL,
    GameName       VARCHAR(300)   NULL,
    GameId         INT            NULL,
    MachineId      INT            NULL,
    ProductPos     VARCHAR(300)   NULL,
    ProductName    VARCHAR(300)   NULL,
    ProductValue   FLOAT          NULL,
    LoadBatchId    UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_stg_Transactions_LoadBatchId DEFAULT NEWID(),
    LoadedAtUtc    DATETIME2(7)   NOT NULL CONSTRAINT DF_stg_Transactions_LoadedAtUtc DEFAULT SYSUTCDATETIME()
);
GO

CREATE NONCLUSTERED INDEX IX_stg_Transactions_Type_Timestamp
    ON stg.Transactions (Type, Timestamp)
    INCLUDE (LocationId, CustomerId, GameId, MachineId, ProductPos, ProductName, ProductValue);
GO
