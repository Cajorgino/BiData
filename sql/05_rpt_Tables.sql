USE ArcadeAnalytics;
GO

IF OBJECT_ID(N'rpt.FactLocationDailyMetrics', N'U') IS NOT NULL DROP TABLE rpt.FactLocationDailyMetrics;
GO
CREATE TABLE rpt.FactLocationDailyMetrics
(
    LocationKey              INT           NOT NULL,
    DateKey                  INT           NOT NULL,
    TotalPlays               BIGINT        NOT NULL,
    TotalSpend               DECIMAL(19,4) NOT NULL,
    TotalInitialSpend        DECIMAL(19,4) NOT NULL,
    TotalRechargeSpend       DECIMAL(19,4) NOT NULL,
    RechargeSaleCount        INT           NOT NULL,
    ActiveGameCount          INT           NOT NULL,
    ActiveMachineCount       INT           NOT NULL,
    CONSTRAINT PK_rpt_FactLocationDailyMetrics PRIMARY KEY CLUSTERED (LocationKey, DateKey)
);
GO

IF OBJECT_ID(N'rpt.FactLocationPeriodKpi', N'U') IS NOT NULL DROP TABLE rpt.FactLocationPeriodKpi;
GO
CREATE TABLE rpt.FactLocationPeriodKpi
(
    LocationKey                      INT           NOT NULL,
    PeriodGrain                      CHAR(1)       NOT NULL,  -- D | W | M
    PeriodStartDate                  DATE          NOT NULL,
    UniqueCustomers                  INT           NOT NULL,
    TotalPlays                       BIGINT        NOT NULL,
    AvgPlaysPerCustomer              DECIMAL(19,6) NULL,
    TotalSpend                       DECIMAL(19,4) NOT NULL,
    AvgSpendPerCustomer              DECIMAL(19,6) NULL,
    TotalInitialChargeSpend          DECIMAL(19,4) NOT NULL,
    AvgInitialChargeSpendPerCustomer DECIMAL(19,6) NULL,
    TotalRechargeSpend               DECIMAL(19,4) NOT NULL,
    AvgRechargeSpendPerCustomer      DECIMAL(19,6) NULL,
    AvgRechargeSpendPerSale          DECIMAL(19,6) NULL,
    RechargeRate                     DECIMAL(19,6) NULL,
    ReturningCustomerRate            DECIMAL(19,6) NULL,
    ActiveGames                      INT           NOT NULL,
    ActiveMachines                   INT           NOT NULL,
    CustomersWithSale                INT           NOT NULL,
    CustomersWithPlay                INT           NOT NULL,
    CustomersWithRecharge            INT           NOT NULL,
    CustomersWithInitialInPeriod       INT           NOT NULL,
    ReturningCustomers               INT           NOT NULL,
    RechargeSaleCount                INT           NOT NULL,
    CONSTRAINT PK_rpt_FactLocationPeriodKpi PRIMARY KEY CLUSTERED (PeriodGrain, LocationKey, PeriodStartDate)
);
GO

IF OBJECT_ID(N'rpt.FactUpsellDaily', N'U') IS NOT NULL DROP TABLE rpt.FactUpsellDaily;
GO
CREATE TABLE rpt.FactUpsellDaily
(
    LocationKey                   INT           NOT NULL,
    DateKey                       INT           NOT NULL,
    NonUpsellSpend                DECIMAL(19,4) NOT NULL,
    UpsellSpend                   DECIMAL(19,4) NOT NULL,
    TotalUplift                   DECIMAL(19,4) NOT NULL,
    EligibleSaleCount             INT           NOT NULL,
    UpsellChosenSaleCount         INT           NOT NULL,
    EligibleTellerSaleCount         INT           NOT NULL,
    UpsellTellerSaleCount           INT           NOT NULL,
    EligibleKioskSaleCount          INT           NOT NULL,
    UpsellKioskSaleCount            INT           NOT NULL,
    TellerUplift                    DECIMAL(19,4) NOT NULL,
    KioskUplift                     DECIMAL(19,4) NOT NULL,
    CustomersWithSale               INT           NOT NULL,
    CustomersWithUpsell             INT           NOT NULL,
    CustomersNonUpsellOnly          INT           NOT NULL,
    CustomersUpsell                 INT           NOT NULL,
    NonUpsellCustomerSpend          DECIMAL(19,4) NOT NULL,
    UpsellCustomerSpend             DECIMAL(19,4) NOT NULL,
    NonUpsellInitialSpend           DECIMAL(19,4) NOT NULL,
    UpsellInitialSpend              DECIMAL(19,4) NOT NULL,
    NonUpsellRechargeSpend          DECIMAL(19,4) NOT NULL,
    UpsellRechargeSpend             DECIMAL(19,4) NOT NULL,
    TellerUpsellCustomerCount       INT           NOT NULL,
    KioskUpsellCustomerCount        INT           NOT NULL,
    CONSTRAINT PK_rpt_FactUpsellDaily PRIMARY KEY CLUSTERED (LocationKey, DateKey)
);
GO

/* Report 2 islands — same structure, duplicated for disconnected filtering in PBI */
IF OBJECT_ID(N'rpt.FactUpsellKpiByLocation_A', N'U') IS NOT NULL DROP TABLE rpt.FactUpsellKpiByLocation_A;
GO
CREATE TABLE rpt.FactUpsellKpiByLocation_A
(
    LocationKey   INT NOT NULL,
    DateKey       INT NOT NULL,
    CONSTRAINT PK_rpt_FactUpsellKpiByLocation_A PRIMARY KEY CLUSTERED (LocationKey, DateKey)
);
GO

IF OBJECT_ID(N'rpt.FactUpsellKpiByLocation_B', N'U') IS NOT NULL DROP TABLE rpt.FactUpsellKpiByLocation_B;
GO
CREATE TABLE rpt.FactUpsellKpiByLocation_B
(
    LocationKey   INT NOT NULL,
    DateKey       INT NOT NULL,
    CONSTRAINT PK_rpt_FactUpsellKpiByLocation_B PRIMARY KEY CLUSTERED (LocationKey, DateKey)
);
GO

/* PBI dimension copies for island A / B */
IF OBJECT_ID(N'rpt.DimLocation_A', N'U') IS NOT NULL DROP TABLE rpt.DimLocation_A;
GO
CREATE TABLE rpt.DimLocation_A
(
    LocationKey    INT          NOT NULL,
    LocationId     INT          NOT NULL,
    LocationName   VARCHAR(300) NOT NULL,
    CONSTRAINT PK_rpt_DimLocation_A PRIMARY KEY CLUSTERED (LocationKey)
);
GO

IF OBJECT_ID(N'rpt.DimLocation_B', N'U') IS NOT NULL DROP TABLE rpt.DimLocation_B;
GO
CREATE TABLE rpt.DimLocation_B
(
    LocationKey    INT          NOT NULL,
    LocationId     INT          NOT NULL,
    LocationName   VARCHAR(300) NOT NULL,
    CONSTRAINT PK_rpt_DimLocation_B PRIMARY KEY CLUSTERED (LocationKey)
);
GO

IF OBJECT_ID(N'rpt.DimDate_A', N'U') IS NOT NULL DROP TABLE rpt.DimDate_A;
GO
CREATE TABLE rpt.DimDate_A
(
    DateKey          INT  NOT NULL,
    CalendarDate     DATE NOT NULL,
    WeekStartDate    DATE NOT NULL,
    MonthStartDate   DATE NOT NULL,
    [Year]           SMALLINT NOT NULL,
    [Month]          TINYINT NOT NULL,
    CONSTRAINT PK_rpt_DimDate_A PRIMARY KEY CLUSTERED (DateKey)
);
GO

IF OBJECT_ID(N'rpt.DimDate_B', N'U') IS NOT NULL DROP TABLE rpt.DimDate_B;
GO
CREATE TABLE rpt.DimDate_B
(
    DateKey          INT  NOT NULL,
    CalendarDate     DATE NOT NULL,
    WeekStartDate    DATE NOT NULL,
    MonthStartDate   DATE NOT NULL,
    [Year]           SMALLINT NOT NULL,
    [Month]          TINYINT NOT NULL,
    CONSTRAINT PK_rpt_DimDate_B PRIMARY KEY CLUSTERED (DateKey)
);
GO

/* Conformed reporting dim for Report 1 */
IF OBJECT_ID(N'rpt.DimLocation', N'U') IS NOT NULL DROP TABLE rpt.DimLocation;
GO
CREATE TABLE rpt.DimLocation
(
    LocationKey    INT          NOT NULL,
    LocationId     INT          NOT NULL,
    LocationName   VARCHAR(300) NOT NULL,
    CONSTRAINT PK_rpt_DimLocation PRIMARY KEY CLUSTERED (LocationKey)
);
GO

IF OBJECT_ID(N'rpt.DimDate', N'U') IS NOT NULL DROP TABLE rpt.DimDate;
GO
CREATE TABLE rpt.DimDate
(
    DateKey          INT  NOT NULL,
    CalendarDate     DATE NOT NULL,
    WeekStartDate    DATE NOT NULL,
    MonthStartDate   DATE NOT NULL,
    PeriodGrain      CHAR(1) NOT NULL,
    PeriodStartDate  DATE NOT NULL,
    [Year]           SMALLINT NOT NULL,
    [Month]          TINYINT NOT NULL,
    CONSTRAINT PK_rpt_DimDate PRIMARY KEY CLUSTERED (DateKey, PeriodGrain, PeriodStartDate)
);
GO

/* Bridge view table for Report 2 daily facts exposed to both islands (denormalized import) */
IF OBJECT_ID(N'rpt.FactUpsellDaily_A', N'U') IS NOT NULL DROP TABLE rpt.FactUpsellDaily_A;
GO
CREATE TABLE rpt.FactUpsellDaily_A
(
    LocationKey                   INT           NOT NULL,
    DateKey                       INT           NOT NULL,
    NonUpsellSpend                DECIMAL(19,4) NOT NULL,
    UpsellSpend                   DECIMAL(19,4) NOT NULL,
    TotalUplift                   DECIMAL(19,4) NOT NULL,
    EligibleSaleCount             INT           NOT NULL,
    UpsellChosenSaleCount         INT           NOT NULL,
    EligibleTellerSaleCount         INT           NOT NULL,
    UpsellTellerSaleCount           INT           NOT NULL,
    EligibleKioskSaleCount          INT           NOT NULL,
    UpsellKioskSaleCount            INT           NOT NULL,
    TellerUplift                    DECIMAL(19,4) NOT NULL,
    KioskUplift                     DECIMAL(19,4) NOT NULL,
    CustomersWithSale               INT           NOT NULL,
    CustomersWithUpsell             INT           NOT NULL,
    CustomersNonUpsellOnly          INT           NOT NULL,
    CustomersUpsell                 INT           NOT NULL,
    NonUpsellCustomerSpend          DECIMAL(19,4) NOT NULL,
    UpsellCustomerSpend             DECIMAL(19,4) NOT NULL,
    NonUpsellInitialSpend           DECIMAL(19,4) NOT NULL,
    UpsellInitialSpend              DECIMAL(19,4) NOT NULL,
    NonUpsellRechargeSpend          DECIMAL(19,4) NOT NULL,
    UpsellRechargeSpend             DECIMAL(19,4) NOT NULL,
    TellerUpsellCustomerCount       INT           NOT NULL,
    KioskUpsellCustomerCount        INT           NOT NULL,
    CONSTRAINT PK_rpt_FactUpsellDaily_A PRIMARY KEY CLUSTERED (LocationKey, DateKey)
);
GO

IF OBJECT_ID(N'rpt.FactUpsellDaily_B', N'U') IS NOT NULL DROP TABLE rpt.FactUpsellDaily_B;
GO
CREATE TABLE rpt.FactUpsellDaily_B
(
    LocationKey                   INT           NOT NULL,
    DateKey                       INT           NOT NULL,
    NonUpsellSpend                DECIMAL(19,4) NOT NULL,
    UpsellSpend                   DECIMAL(19,4) NOT NULL,
    TotalUplift                   DECIMAL(19,4) NOT NULL,
    EligibleSaleCount             INT           NOT NULL,
    UpsellChosenSaleCount         INT           NOT NULL,
    EligibleTellerSaleCount         INT           NOT NULL,
    UpsellTellerSaleCount           INT           NOT NULL,
    EligibleKioskSaleCount          INT           NOT NULL,
    UpsellKioskSaleCount            INT           NOT NULL,
    TellerUplift                    DECIMAL(19,4) NOT NULL,
    KioskUplift                     DECIMAL(19,4) NOT NULL,
    CustomersWithSale               INT           NOT NULL,
    CustomersWithUpsell             INT           NOT NULL,
    CustomersNonUpsellOnly          INT           NOT NULL,
    CustomersUpsell                 INT           NOT NULL,
    NonUpsellCustomerSpend          DECIMAL(19,4) NOT NULL,
    UpsellCustomerSpend             DECIMAL(19,4) NOT NULL,
    NonUpsellInitialSpend           DECIMAL(19,4) NOT NULL,
    UpsellInitialSpend              DECIMAL(19,4) NOT NULL,
    NonUpsellRechargeSpend          DECIMAL(19,4) NOT NULL,
    UpsellRechargeSpend             DECIMAL(19,4) NOT NULL,
    TellerUpsellCustomerCount       INT           NOT NULL,
    KioskUpsellCustomerCount        INT           NOT NULL,
    CONSTRAINT PK_rpt_FactUpsellDaily_B PRIMARY KEY CLUSTERED (LocationKey, DateKey)
);
GO
