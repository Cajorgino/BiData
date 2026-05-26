USE ArcadeAnalytics;
GO

/* DimDate */
IF OBJECT_ID(N'dw.DimDate', N'U') IS NOT NULL DROP TABLE dw.DimDate;
GO
CREATE TABLE dw.DimDate
(
    DateKey          INT          NOT NULL,  -- yyyymmdd
    CalendarDate     DATE         NOT NULL,
    [Year]           SMALLINT     NOT NULL,
    [Quarter]        TINYINT      NOT NULL,
    [Month]          TINYINT      NOT NULL,
    MonthName        VARCHAR(20)  NOT NULL,
    [DayOfMonth]     TINYINT      NOT NULL,
    DayOfWeek        TINYINT      NOT NULL,  -- 1=Mon .. 7=Sun (DATEFIRST 1)
    DayName          VARCHAR(10)  NOT NULL,
    ISOWeek          SMALLINT     NOT NULL,
    ISOYear          SMALLINT     NOT NULL,
    WeekStartDate    DATE         NOT NULL,
    WeekEndDate      DATE         NOT NULL,
    MonthStartDate   DATE         NOT NULL,
    MonthEndDate     DATE         NOT NULL,
    CONSTRAINT PK_dw_DimDate PRIMARY KEY CLUSTERED (DateKey),
    CONSTRAINT UQ_dw_DimDate_CalendarDate UNIQUE (CalendarDate)
);
GO

/* DimLocation */
IF OBJECT_ID(N'dw.DimLocation', N'U') IS NOT NULL DROP TABLE dw.DimLocation;
GO
CREATE TABLE dw.DimLocation
(
    LocationKey    INT          NOT NULL IDENTITY(1,1),
    LocationId     INT          NOT NULL,
    LocationName   VARCHAR(300) NOT NULL,
    CONSTRAINT PK_dw_DimLocation PRIMARY KEY CLUSTERED (LocationKey),
    CONSTRAINT UQ_dw_DimLocation_LocationId UNIQUE (LocationId)
);
GO

/* DimCustomer */
IF OBJECT_ID(N'dw.DimCustomer', N'U') IS NOT NULL DROP TABLE dw.DimCustomer;
GO
CREATE TABLE dw.DimCustomer
(
    CustomerKey   INT    NOT NULL IDENTITY(1,1),
    CustomerId    BIGINT NOT NULL,
    CONSTRAINT PK_dw_DimCustomer PRIMARY KEY CLUSTERED (CustomerKey),
    CONSTRAINT UQ_dw_DimCustomer_CustomerId UNIQUE (CustomerId)
);
GO

/* DimProduct */
IF OBJECT_ID(N'dw.DimProduct', N'U') IS NOT NULL DROP TABLE dw.DimProduct;
GO
CREATE TABLE dw.DimProduct
(
    ProductKey          INT          NOT NULL IDENTITY(1,1),
    ProductName         VARCHAR(300) NOT NULL,
    IsUpsellEligible    BIT          NOT NULL,
    IsUpsellProduct     BIT          NOT NULL,
    BaseProductName     VARCHAR(300) NULL,
    UpsellPairKey       INT          NULL,
    CONSTRAINT PK_dw_DimProduct PRIMARY KEY CLUSTERED (ProductKey),
    CONSTRAINT UQ_dw_DimProduct_ProductName UNIQUE (ProductName)
);
GO

/* DimGame */
IF OBJECT_ID(N'dw.DimGame', N'U') IS NOT NULL DROP TABLE dw.DimGame;
GO
CREATE TABLE dw.DimGame
(
    GameKey     INT          NOT NULL IDENTITY(1,1),
    GameId      INT          NOT NULL,
    GameName    VARCHAR(300) NOT NULL,
    CONSTRAINT PK_dw_DimGame PRIMARY KEY CLUSTERED (GameKey),
    CONSTRAINT UQ_dw_DimGame_GameId UNIQUE (GameId)
);
GO

/* DimMachine */
IF OBJECT_ID(N'dw.DimMachine', N'U') IS NOT NULL DROP TABLE dw.DimMachine;
GO
CREATE TABLE dw.DimMachine
(
    MachineKey    INT NOT NULL IDENTITY(1,1),
    MachineId     INT NOT NULL,
    LocationKey   INT NOT NULL,
    CONSTRAINT PK_dw_DimMachine PRIMARY KEY CLUSTERED (MachineKey),
    CONSTRAINT UQ_dw_DimMachine_MachineId_LocationKey UNIQUE (MachineId, LocationKey)
);
GO

/* DimPointOfSale */
IF OBJECT_ID(N'dw.DimPointOfSale', N'U') IS NOT NULL DROP TABLE dw.DimPointOfSale;
GO
CREATE TABLE dw.DimPointOfSale
(
    PointOfSaleKey   INT         NOT NULL IDENTITY(1,1),
    PointOfSaleName  VARCHAR(50) NOT NULL,
    CONSTRAINT PK_dw_DimPointOfSale PRIMARY KEY CLUSTERED (PointOfSaleKey),
    CONSTRAINT UQ_dw_DimPointOfSale_Name UNIQUE (PointOfSaleName)
);
GO

/* DimUpsellPair */
IF OBJECT_ID(N'dw.DimUpsellPair', N'U') IS NOT NULL DROP TABLE dw.DimUpsellPair;
GO
CREATE TABLE dw.DimUpsellPair
(
    UpsellPairKey    INT          NOT NULL IDENTITY(1,1),
    BaseProductName  VARCHAR(300) NOT NULL,
    UpsellProductName VARCHAR(300) NOT NULL,
    UpliftAmount     DECIMAL(19,4) NOT NULL,
    CONSTRAINT PK_dw_DimUpsellPair PRIMARY KEY CLUSTERED (UpsellPairKey),
    CONSTRAINT UQ_dw_DimUpsellPair_Base UNIQUE (BaseProductName)
);
GO
