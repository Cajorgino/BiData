USE ArcadeAnalytics;
GO

IF OBJECT_ID(N'dw.FactSale', N'U') IS NOT NULL DROP TABLE dw.FactSale;
GO
CREATE TABLE dw.FactSale
(
    FactSaleKey           BIGINT        NOT NULL IDENTITY(1,1),
    DateKey               INT           NOT NULL,
    LocationKey           INT           NOT NULL,
    CustomerKey           INT           NOT NULL,
    ProductKey            INT           NOT NULL,
    PointOfSaleKey        INT           NOT NULL,
    UpsellPairKey         INT           NULL,
    TransactionTimestamp  DATETIME2(7)  NOT NULL,
    SaleAmount            DECIMAL(19,4) NOT NULL,
    ChargeType            CHAR(8)       NOT NULL,  -- INITIAL | RECHARGE
    IsInitialCharge       BIT           NOT NULL,
    IsUpsellEligible      BIT           NOT NULL,
    IsUpsellChosen        BIT           NOT NULL,
    UpliftAmount          DECIMAL(19,4) NOT NULL,
    SaleRankAtLocation    INT           NOT NULL,
    CONSTRAINT PK_dw_FactSale PRIMARY KEY NONCLUSTERED (FactSaleKey)
);
GO

IF OBJECT_ID(N'dw.FactPlay', N'U') IS NOT NULL DROP TABLE dw.FactPlay;
GO
CREATE TABLE dw.FactPlay
(
    FactPlayKey           BIGINT       NOT NULL IDENTITY(1,1),
    DateKey               INT          NOT NULL,
    LocationKey           INT          NOT NULL,
    CustomerKey           INT          NOT NULL,
    GameKey               INT          NOT NULL,
    MachineKey            INT          NOT NULL,
    TransactionTimestamp  DATETIME2(7) NOT NULL,
    PlayCount             INT          NOT NULL CONSTRAINT DF_dw_FactPlay_PlayCount DEFAULT (1),
    CONSTRAINT PK_dw_FactPlay PRIMARY KEY NONCLUSTERED (FactPlayKey)
);
GO

IF OBJECT_ID(N'dw.FactCustomerLocationDaily', N'U') IS NOT NULL DROP TABLE dw.FactCustomerLocationDaily;
GO
CREATE TABLE dw.FactCustomerLocationDaily
(
    LocationKey            INT           NOT NULL,
    CustomerKey            INT           NOT NULL,
    DateKey                INT           NOT NULL,
    VisitFlag              BIT           NOT NULL,
    HasSaleFlag            BIT           NOT NULL,
    HasPlayFlag            BIT           NOT NULL,
    DailySpend             DECIMAL(19,4) NOT NULL,
    DailyInitialSpend      DECIMAL(19,4) NOT NULL,
    DailyRechargeSpend     DECIMAL(19,4) NOT NULL,
    HasRechargeSaleFlag    BIT           NOT NULL,
    HasInitialSaleFlag     BIT           NOT NULL,
    HasUpsellSaleFlag      BIT           NOT NULL,
    CONSTRAINT PK_dw_FactCustomerLocationDaily PRIMARY KEY CLUSTERED (LocationKey, DateKey, CustomerKey)
);
GO
