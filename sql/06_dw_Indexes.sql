USE ArcadeAnalytics;
GO

/* Columnstore on large facts (skip if edition does not support CCI) */
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dw.FactSale') AND name = N'CCI_dw_FactSale'
)
BEGIN
    CREATE CLUSTERED COLUMNSTORE INDEX CCI_dw_FactSale ON dw.FactSale;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dw.FactPlay') AND name = N'CCI_dw_FactPlay'
)
BEGIN
    CREATE CLUSTERED COLUMNSTORE INDEX CCI_dw_FactPlay ON dw.FactPlay;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dw.FactSale') AND name = N'IX_dw_FactSale_Location_Date'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_dw_FactSale_Location_Date
        ON dw.FactSale (LocationKey, DateKey)
        INCLUDE (CustomerKey, SaleAmount, ChargeType, IsUpsellChosen, UpliftAmount, PointOfSaleKey);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dw.FactPlay') AND name = N'IX_dw_FactPlay_Location_Date'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_dw_FactPlay_Location_Date
        ON dw.FactPlay (LocationKey, DateKey)
        INCLUDE (CustomerKey, GameKey, MachineKey);
END;
GO
