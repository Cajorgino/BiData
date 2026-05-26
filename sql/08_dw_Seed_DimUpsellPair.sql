USE ArcadeAnalytics;
GO

TRUNCATE TABLE dw.DimUpsellPair;
GO

INSERT INTO dw.DimUpsellPair (BaseProductName, UpsellProductName, UpliftAmount)
VALUES
    (N'Card $20',  N'Offer $25',  5),
    (N'Card $40',  N'Offer $50',  10),
    (N'Card $70',  N'Offer $90',  20),
    (N'Card $90',  N'Offer $130', 40);
GO

INSERT INTO dw.DimPointOfSale (PointOfSaleName)
VALUES (N'Kiosk'), (N'Teller');
GO

/* Unknown game for null GameId in PLAY */
IF NOT EXISTS (SELECT 1 FROM dw.DimGame WHERE GameId = -1)
    INSERT INTO dw.DimGame (GameId, GameName) VALUES (-1, N'Unknown');
GO
