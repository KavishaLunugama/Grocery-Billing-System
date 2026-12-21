/* =====================================================================
   GROCERY BILLING SYSTEM  -  SQL Server database script
   ---------------------------------------------------------------------
   How to use (SQL Server Management Studio):
     1. Open SSMS and connect to your SQL Server instance.
     2. File > Open > File...  and choose this DatabaseScript.sql
     3. Press F5 (Execute).  The script creates the database
        [GroceryBillingDB], all tables, constraints, indexes, views and
        loads the demo data.
   Re-running the script rebuilds the tables and restores the demo data
   (the database itself is only created if it does not exist yet).

   Demo logins
       admin      /  Admin@123    (Administrator)
       cashier1   /  Cashier@123  (Cashier)
       cashier2   /  Cashier@123  (Cashier)
   ===================================================================== */
SET NOCOUNT ON;
GO

USE [master];
GO

IF DB_ID(N'GroceryBillingDB') IS NULL
BEGIN
    CREATE DATABASE [GroceryBillingDB];
END
GO

USE [GroceryBillingDB];
GO

/* ---------------------------------------------------------------- clean up */
IF OBJECT_ID(N'dbo.vwSalesSummary', N'V') IS NOT NULL DROP VIEW dbo.vwSalesSummary;
IF OBJECT_ID(N'dbo.vwLowStockProducts', N'V') IS NOT NULL DROP VIEW dbo.vwLowStockProducts;
IF OBJECT_ID(N'dbo.SaleItems', N'U') IS NOT NULL DROP TABLE dbo.SaleItems;
IF OBJECT_ID(N'dbo.Sales', N'U') IS NOT NULL DROP TABLE dbo.Sales;
IF OBJECT_ID(N'dbo.Products', N'U') IS NOT NULL DROP TABLE dbo.Products;
IF OBJECT_ID(N'dbo.Users', N'U') IS NOT NULL DROP TABLE dbo.Users;
IF OBJECT_ID(N'dbo.Categories', N'U') IS NOT NULL DROP TABLE dbo.Categories;
GO

/* ------------------------------------------------------------------ tables */
CREATE TABLE dbo.Categories
(
    CategoryId    INT            IDENTITY(1,1) NOT NULL,
    CategoryName  NVARCHAR(100)  NOT NULL,
    Description   NVARCHAR(500)  NULL,
    CreatedDate   DATETIME       NOT NULL CONSTRAINT DF_Categories_CreatedDate DEFAULT (GETDATE()),
    CONSTRAINT PK_Categories PRIMARY KEY (CategoryId),
    CONSTRAINT UQ_Categories_Name UNIQUE (CategoryName)
);
GO

CREATE TABLE dbo.Users
(
    UserId        INT            IDENTITY(1,1) NOT NULL,
    Username      NVARCHAR(50)   NOT NULL,
    PasswordHash  NVARCHAR(256)  NOT NULL,
    FullName      NVARCHAR(100)  NOT NULL,
    [Role]        NVARCHAR(20)   NOT NULL,
    IsActive      BIT            NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT (1),
    CreatedDate   DATETIME       NOT NULL CONSTRAINT DF_Users_CreatedDate DEFAULT (GETDATE()),
    CONSTRAINT PK_Users PRIMARY KEY (UserId),
    CONSTRAINT UQ_Users_Username UNIQUE (Username),
    CONSTRAINT CK_Users_Role CHECK ([Role] IN (N'Administrator', N'Cashier'))
);
GO

CREATE TABLE dbo.Products
(
    ProductId          INT            IDENTITY(1,1) NOT NULL,
    Barcode            NVARCHAR(50)   NOT NULL,
    ProductName        NVARCHAR(200)  NOT NULL,
    CategoryId         INT            NOT NULL,
    BuyingPrice        DECIMAL(10,2)  NOT NULL,
    SellingPrice       DECIMAL(10,2)  NOT NULL,
    StockQuantity      INT            NOT NULL CONSTRAINT DF_Products_Stock DEFAULT (0),
    MinimumStockLevel  INT            NOT NULL CONSTRAINT DF_Products_MinStock DEFAULT (10),
    IsActive           BIT            NOT NULL CONSTRAINT DF_Products_IsActive DEFAULT (1),
    CreatedDate        DATETIME       NOT NULL CONSTRAINT DF_Products_CreatedDate DEFAULT (GETDATE()),
    CONSTRAINT PK_Products PRIMARY KEY (ProductId),
    CONSTRAINT UQ_Products_Barcode UNIQUE (Barcode),
    CONSTRAINT FK_Products_Categories FOREIGN KEY (CategoryId) REFERENCES dbo.Categories (CategoryId),
    CONSTRAINT CK_Products_BuyingPrice CHECK (BuyingPrice >= 0),
    CONSTRAINT CK_Products_SellingPrice CHECK (SellingPrice >= 0),
    CONSTRAINT CK_Products_Stock CHECK (StockQuantity >= 0),
    CONSTRAINT CK_Products_MinStock CHECK (MinimumStockLevel >= 0)
);
GO

CREATE TABLE dbo.Sales
(
    SaleId          INT            IDENTITY(1,1) NOT NULL,
    InvoiceNumber   NVARCHAR(30)   NOT NULL,
    SaleDate        DATETIME       NOT NULL CONSTRAINT DF_Sales_SaleDate DEFAULT (GETDATE()),
    CashierId       INT            NOT NULL,
    CashierName     NVARCHAR(100)  NOT NULL,
    Subtotal        DECIMAL(12,2)  NOT NULL,
    DiscountAmount  DECIMAL(12,2)  NOT NULL CONSTRAINT DF_Sales_Discount DEFAULT (0),
    TaxAmount       DECIMAL(12,2)  NOT NULL CONSTRAINT DF_Sales_Tax DEFAULT (0),
    GrandTotal      DECIMAL(12,2)  NOT NULL,
    PaymentMethod   NVARCHAR(20)   NOT NULL CONSTRAINT DF_Sales_Method DEFAULT (N'Cash'),
    AmountPaid      DECIMAL(12,2)  NOT NULL CONSTRAINT DF_Sales_Paid DEFAULT (0),
    ChangeAmount    DECIMAL(12,2)  NOT NULL CONSTRAINT DF_Sales_Change DEFAULT (0),
    Notes           NVARCHAR(250)  NULL,
    CONSTRAINT PK_Sales PRIMARY KEY (SaleId),
    CONSTRAINT UQ_Sales_InvoiceNumber UNIQUE (InvoiceNumber),
    CONSTRAINT FK_Sales_Users FOREIGN KEY (CashierId) REFERENCES dbo.Users (UserId),
    CONSTRAINT CK_Sales_Amounts CHECK (Subtotal >= 0 AND DiscountAmount >= 0 AND TaxAmount >= 0 AND GrandTotal >= 0),
    CONSTRAINT CK_Sales_Totals CHECK (GrandTotal = Subtotal - DiscountAmount + TaxAmount),
    CONSTRAINT CK_Sales_Method CHECK (PaymentMethod IN (N'Cash', N'Card', N'Online')),
    CONSTRAINT CK_Sales_Payment CHECK (AmountPaid >= GrandTotal AND ChangeAmount = AmountPaid - GrandTotal)
);
GO

CREATE TABLE dbo.SaleItems
(
    SaleItemId       INT            IDENTITY(1,1) NOT NULL,
    SaleId           INT            NOT NULL,
    ProductId        INT            NOT NULL,
    ProductName      NVARCHAR(200)  NOT NULL,
    Barcode          NVARCHAR(50)   NOT NULL,
    Quantity         INT            NOT NULL,
    UnitPrice        DECIMAL(10,2)  NOT NULL,
    DiscountPercent  DECIMAL(5,2)   NOT NULL CONSTRAINT DF_SaleItems_DiscPct DEFAULT (0),
    Discount         DECIMAL(12,2)  NOT NULL CONSTRAINT DF_SaleItems_Disc DEFAULT (0),
    TaxPercent       DECIMAL(5,2)   NOT NULL CONSTRAINT DF_SaleItems_TaxPct DEFAULT (0),
    Tax              DECIMAL(12,2)  NOT NULL CONSTRAINT DF_SaleItems_Tax DEFAULT (0),
    LineTotal        DECIMAL(12,2)  NOT NULL,
    CONSTRAINT PK_SaleItems PRIMARY KEY (SaleItemId),
    CONSTRAINT FK_SaleItems_Sales FOREIGN KEY (SaleId) REFERENCES dbo.Sales (SaleId) ON DELETE CASCADE,
    CONSTRAINT FK_SaleItems_Products FOREIGN KEY (ProductId) REFERENCES dbo.Products (ProductId),
    CONSTRAINT CK_SaleItems_Qty CHECK (Quantity > 0),
    CONSTRAINT CK_SaleItems_Amounts CHECK (UnitPrice >= 0 AND Discount >= 0 AND Tax >= 0 AND LineTotal >= 0),
    CONSTRAINT CK_SaleItems_DiscPct CHECK (DiscountPercent BETWEEN 0 AND 100),
    CONSTRAINT CK_SaleItems_TaxPct CHECK (TaxPercent BETWEEN 0 AND 100),
    CONSTRAINT CK_SaleItems_LineTotal CHECK (LineTotal = Quantity * UnitPrice - Discount + Tax)
);
GO

/* ----------------------------------------------------------------- indexes */
CREATE INDEX IX_Products_CategoryId    ON dbo.Products (CategoryId);
CREATE INDEX IX_Products_ProductName   ON dbo.Products (ProductName);
CREATE INDEX IX_Sales_SaleDate         ON dbo.Sales (SaleDate);
CREATE INDEX IX_Sales_CashierId        ON dbo.Sales (CashierId);
CREATE INDEX IX_SaleItems_SaleId       ON dbo.SaleItems (SaleId);
CREATE INDEX IX_SaleItems_ProductId    ON dbo.SaleItems (ProductId);
GO

/* ------------------------------------------------------------------- views */
CREATE VIEW dbo.vwLowStockProducts
AS
SELECT  p.ProductId, p.Barcode, p.ProductName, p.CategoryId, c.CategoryName,
        p.BuyingPrice, p.SellingPrice, p.StockQuantity, p.MinimumStockLevel,
        CASE WHEN p.StockQuantity = 0 THEN N'Out of Stock' ELSE N'Low Stock' END AS StockStatus
FROM    dbo.Products AS p
        INNER JOIN dbo.Categories AS c ON c.CategoryId = p.CategoryId
WHERE   p.IsActive = 1
        AND p.StockQuantity <= p.MinimumStockLevel;
GO

CREATE VIEW dbo.vwSalesSummary
AS
SELECT  s.SaleId, s.InvoiceNumber, s.SaleDate, s.CashierId, s.CashierName,
        s.Subtotal, s.DiscountAmount, s.TaxAmount, s.GrandTotal,
        s.PaymentMethod, s.AmountPaid, s.ChangeAmount,
        COUNT(si.SaleItemId) AS ItemCount,
        ISNULL(SUM(si.Quantity), 0) AS TotalQuantity
FROM    dbo.Sales AS s
        LEFT JOIN dbo.SaleItems AS si ON si.SaleId = s.SaleId
GROUP BY s.SaleId, s.InvoiceNumber, s.SaleDate, s.CashierId, s.CashierName,
         s.Subtotal, s.DiscountAmount, s.TaxAmount, s.GrandTotal,
         s.PaymentMethod, s.AmountPaid, s.ChangeAmount;
GO

/* -------------------------------------------------------------- demo data */
INSERT INTO dbo.Categories (CategoryName, Description) VALUES
    (N'Dairy', N'Milk, cheese, yoghurt and eggs'),
    (N'Bakery', N'Bread, buns and baked items'),
    (N'Grocery Items', N'Rice, flour, pulses, sugar and cooking essentials'),
    (N'Fruits', N'Fresh fruits'),
    (N'Vegetables', N'Fresh vegetables and greens'),
    (N'Beverages', N'Tea, coffee, soft drinks and juices'),
    (N'Snacks', N'Biscuits, chips, noodles and confectionery'),
    (N'Household Items', N'Cleaning and household products'),
    (N'Personal Care', N'Soap, shampoo, toothpaste and hygiene'),
    (N'Sauces & Condiments', N'Sauces, spices and condiments'),
    (N'Baking', N'Baking ingredients');
GO

-- Passwords are stored as salted PBKDF2-SHA256 hashes (never as plain text).
INSERT INTO dbo.Users (Username, PasswordHash, FullName, [Role], IsActive, CreatedDate) VALUES
    (N'admin', N'PBKDF2$100000$pU3KGCUwux1tEyze1iN7Lg==$Up2GR4CDtQ0YzpO0Ly8QH+wsLIPQmv3EckN7dcbDhdI=', N'Administrator', N'Administrator', 1, '2025-08-01T09:00:00'),
    (N'cashier1', N'PBKDF2$100000$2R4/ch/LGXEXRJTWSTydXA==$K8oZdnHerRMrh5HkfGsTTiOwSvGHy/ur3wn5zhI7Mn8=', N'John Smith', N'Cashier', 1, '2025-08-05T10:15:00'),
    (N'cashier2', N'PBKDF2$100000$NGC+MSAeaf7aoO7ouZl/XA==$fHTD92xp0mrXDQ23xo5V6Y0O3LjYQoAX/COugwOBz9w=', N'Mary Johnson', N'Cashier', 1, '2025-08-06T11:20:00'),
    (N'user01', N'PBKDF2$100000$fCmZ/a/lkyU81lSvTfrXFA==$KPJDtKPvM26b+ukNV8OtBtmj+SfVoQenPUzAvCfeXHs=', N'Robert Wilson', N'Cashier', 1, '2025-08-10T14:30:00'),
    (N'user02', N'PBKDF2$100000$J6Cus/7pIy+K8iEfnuSRxQ==$0yNPH9ci38y+nN9Fx8jFIprysF3CbsnCabBfKbaHZRw=', N'Lisa Brown', N'Cashier', 1, '2025-08-12T16:45:00'),
    (N'user03', N'PBKDF2$100000$sQvstVY7/B5vk0J+y8j+KQ==$1kiTLSqPPupR/kYzFLNC6HogFMQtDOQemTeCLQ0b860=', N'David Miller', N'Administrator', 0, '2025-08-15T09:10:00'),
    (N'user04', N'PBKDF2$100000$VeXNjkbcjtS3wnZNKlpNdg==$R5XM8QOyVNWLp8ePw+HRQ1AKX+uCI2Hiw1TrAoTo/go=', N'Sarah Davis', N'Cashier', 1, '2025-08-18T13:25:00'),
    (N'user05', N'PBKDF2$100000$dwb4XYaQAkrWvaNAG+nIyw==$jgn3BaR73+09mWOsJAaHHJl+nTeMf41eklYk8LGjQHM=', N'James Wilson', N'Cashier', 1, '2025-08-20T11:40:00');
GO

INSERT INTO dbo.Products (Barcode, ProductName, CategoryId, BuyingPrice, SellingPrice, StockQuantity, MinimumStockLevel) VALUES
    (N'123456789012', N'Fresh Milk', 1, 50.00, 65.00, 100, 10),
    (N'123456789013', N'Bread', 2, 20.00, 28.00, 50, 5),
    (N'123456789014', N'Rice (1kg)', 3, 60.00, 80.00, 75, 10),
    (N'123456789015', N'Apple', 4, 30.00, 45.00, 40, 5),
    (N'123456789016', N'Potato', 5, 15.00, 25.00, 60, 10),
    (N'123456789017', N'Coca Cola 500ml', 6, 25.00, 35.00, 120, 15),
    (N'123456789018', N'Cooking Oil 1L', 3, 140.00, 180.00, 30, 5),
    (N'123456789019', N'Eggs (12 pcs)', 1, 80.00, 110.00, 25, 5),
    (N'123456789020', N'Chips', 7, 20.00, 30.00, 80, 10),
    (N'123456789021', N'Toothpaste', 8, 40.00, 60.00, 45, 10),
    (N'8901234567890', N'Rice 5kg', 3, 400.00, 450.00, 60, 10),
    (N'8901111222333', N'Milk 1L', 1, 100.00, 120.00, 80, 15),
    (N'8902223344556', N'Sandwich Bread', 2, 50.00, 60.00, 70, 10),
    (N'8903334455667', N'Sugar 1kg', 3, 70.00, 80.00, 150, 20),
    (N'4791001000011', N'Red Dhal 1kg', 3, 260.00, 310.00, 9, 15),
    (N'4791001000028', N'Wheat Flour 1kg', 3, 170.00, 205.00, 8, 15),
    (N'4791001000035', N'Coconut Oil 1L', 3, 520.00, 600.00, 6, 10),
    (N'4791001000042', N'Salt 400g', 3, 60.00, 80.00, 90, 15),
    (N'4791001000059', N'Tomato Sauce 400g', 10, 180.00, 230.00, 7, 15),
    (N'4791001000066', N'Chilli Powder 100g', 10, 140.00, 180.00, 40, 10),
    (N'4791001000073', N'Soya Sauce 200ml', 10, 130.00, 165.00, 35, 8),
    (N'4791001000080', N'Instant Noodles', 7, 70.00, 95.00, 9, 20),
    (N'4791001000097', N'Chocolate Biscuits', 7, 90.00, 120.00, 10, 25),
    (N'4791001000103', N'Cream Crackers 190g', 7, 110.00, 140.00, 65, 15),
    (N'4791001000110', N'Banana (1kg)', 4, 150.00, 200.00, 35, 8),
    (N'4791001000127', N'Orange (1kg)', 4, 380.00, 450.00, 28, 8),
    (N'4791001000134', N'Carrot (1kg)', 5, 220.00, 280.00, 25, 8),
    (N'4791001000141', N'Tomato (1kg)', 5, 260.00, 320.00, 30, 10),
    (N'4791001000158', N'Big Onion (1kg)', 5, 240.00, 300.00, 55, 12),
    (N'4791001000165', N'Ceylon Tea 400g', 6, 480.00, 580.00, 40, 10),
    (N'4791001000172', N'Orange Juice 1L', 6, 320.00, 395.00, 6, 12),
    (N'4791001000189', N'Bottled Water 1L', 6, 60.00, 85.00, 150, 30),
    (N'4791001000196', N'Dishwash Liquid 500ml', 8, 240.00, 310.00, 12, 25),
    (N'4791001000202', N'Laundry Detergent 1kg', 8, 430.00, 520.00, 48, 10),
    (N'4791001000219', N'Tissue Paper (Pack)', 8, 120.00, 165.00, 12, 25),
    (N'4791001000226', N'Bath Soap', 9, 70.00, 95.00, 100, 20),
    (N'4791001000233', N'Shampoo 180ml', 9, 250.00, 320.00, 6, 15),
    (N'4791001000240', N'Toothbrush', 9, 90.00, 125.00, 8, 20),
    (N'4791001000257', N'Butter 100g', 1, 330.00, 390.00, 0, 10),
    (N'4791001000264', N'Yoghurt Cup', 1, 55.00, 75.00, 4, 20),
    (N'4791001000271', N'Baking Powder 50g', 11, 90.00, 120.00, 0, 8),
    (N'4791001000288', N'Vanilla Essence 30ml', 11, 160.00, 210.00, 18, 6),
    (N'4791001000295', N'Hamburger Buns (6)', 2, 140.00, 185.00, 22, 8);
GO

-- Demo sales history for the last three weeks (dates are relative to the day the script is run).
DECLARE @SaleId INT;
DECLARE @Day DATETIME;

SET @Day = CAST(CAST(DATEADD(DAY, -21, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 545, @Day), 2, N'John Smith', 2535.00, 52.50, 124.13, 2606.63, N'Cash', 2650.00, 43.37);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000066', 4, 5.00, 36.00, 5.00, 34.20, 718.20),
    (N'123456789016', 3, 10.00, 7.50, 5.00, 3.38, 70.88),
    (N'123456789019', 4, 0.00, 0.00, 5.00, 22.00, 462.00),
    (N'123456789015', 4, 5.00, 9.00, 5.00, 8.55, 179.55),
    (N'4791001000134', 4, 0.00, 0.00, 5.00, 56.00, 1176.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -21, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 627, @Day), 2, N'John Smith', 1220.00, 10.00, 60.50, 1270.50, N'Cash', 1500.00, 229.50);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789016', 4, 10.00, 10.00, 5.00, 4.50, 94.50),
    (N'4791001000134', 4, 0.00, 0.00, 5.00, 56.00, 1176.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -20, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 1084, @Day), 7, N'Sarah Davis', 3456.00, 106.80, 167.46, 3516.66, N'Card', 3516.66, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000202', 3, 0.00, 0.00, 5.00, 78.00, 1638.00),
    (N'8903334455667', 4, 0.00, 0.00, 5.00, 16.00, 336.00),
    (N'4791001000103', 4, 10.00, 56.00, 5.00, 25.20, 529.20),
    (N'4791001000141', 3, 5.00, 48.00, 5.00, 45.60, 957.60),
    (N'123456789013', 2, 5.00, 2.80, 5.00, 2.66, 55.86)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -19, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 985, @Day), 2, N'John Smith', 1965.00, 72.00, 94.65, 1987.65, N'Cash', 2000.00, 12.35);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000066', 4, 0.00, 0.00, 5.00, 36.00, 756.00),
    (N'8901111222333', 4, 0.00, 0.00, 5.00, 24.00, 504.00),
    (N'123456789015', 1, 0.00, 0.00, 5.00, 2.25, 47.25),
    (N'123456789018', 4, 10.00, 72.00, 5.00, 32.40, 680.40)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -19, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 1020, @Day), 3, N'Mary Johnson', 1119.00, 8.40, 55.53, 1166.13, N'Card', 1166.13, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789015', 3, 0.00, 0.00, 5.00, 6.75, 141.75),
    (N'4791001000127', 2, 0.00, 0.00, 5.00, 45.00, 945.00),
    (N'123456789013', 3, 10.00, 8.40, 5.00, 3.78, 79.38)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -19, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-003', DATEADD(MINUTE, 1072, @Day), 3, N'Mary Johnson', 1390.00, 5.00, 69.25, 1454.25, N'Cash', 1500.00, 45.75);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000066', 3, 0.00, 0.00, 5.00, 27.00, 567.00),
    (N'4791001000110', 4, 0.00, 0.00, 5.00, 40.00, 840.00),
    (N'123456789016', 2, 10.00, 5.00, 5.00, 2.25, 47.25)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -18, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 759, @Day), 7, N'Sarah Davis', 1360.00, 26.00, 66.70, 1400.70, N'Cash', 1450.00, 49.30);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000073', 4, 0.00, 0.00, 5.00, 33.00, 693.00),
    (N'4791001000202', 1, 5.00, 26.00, 5.00, 24.70, 518.70),
    (N'123456789018', 1, 0.00, 0.00, 5.00, 9.00, 189.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -18, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 902, @Day), 2, N'John Smith', 1215.00, 0.00, 60.75, 1275.75, N'Cash', 1300.00, 24.25);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000073', 3, 0.00, 0.00, 5.00, 24.75, 519.75),
    (N'4791001000066', 4, 0.00, 0.00, 5.00, 36.00, 756.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -18, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-003', DATEADD(MINUTE, 1032, @Day), 7, N'Sarah Davis', 980.00, 32.50, 47.38, 994.88, N'Card', 994.88, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789016', 2, 5.00, 2.50, 5.00, 2.38, 49.88),
    (N'4791001000110', 3, 5.00, 30.00, 5.00, 28.50, 598.50),
    (N'4791001000073', 2, 0.00, 0.00, 5.00, 16.50, 346.50)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -17, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 614, @Day), 2, N'John Smith', 378.00, 17.50, 18.03, 378.53, N'Cash', 400.00, 21.47);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000134', 1, 5.00, 14.00, 5.00, 13.30, 279.30),
    (N'123456789017', 2, 5.00, 3.50, 5.00, 3.33, 69.83),
    (N'123456789013', 1, 0.00, 0.00, 5.00, 1.40, 29.40)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -17, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 930, @Day), 3, N'Mary Johnson', 1340.00, 48.00, 64.60, 1356.60, N'Cash', 1500.00, 143.40);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000141', 3, 5.00, 48.00, 5.00, 45.60, 957.60),
    (N'123456789017', 4, 0.00, 0.00, 5.00, 7.00, 147.00),
    (N'8902223344556', 4, 0.00, 0.00, 5.00, 12.00, 252.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -17, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-003', DATEADD(MINUTE, 1013, @Day), 7, N'Sarah Davis', 970.00, 27.00, 47.15, 990.15, N'Cash', 1000.00, 9.85);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000189', 2, 0.00, 0.00, 5.00, 8.50, 178.50),
    (N'4791001000226', 4, 5.00, 19.00, 5.00, 18.05, 379.05),
    (N'8903334455667', 1, 10.00, 8.00, 5.00, 3.60, 75.60),
    (N'123456789021', 3, 0.00, 0.00, 5.00, 9.00, 189.00),
    (N'4791001000042', 2, 0.00, 0.00, 5.00, 8.00, 168.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -16, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 903, @Day), 7, N'Sarah Davis', 2330.00, 156.00, 108.70, 2282.70, N'Cash', 2300.00, 17.30);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'8903334455667', 2, 0.00, 0.00, 5.00, 8.00, 168.00),
    (N'4791001000103', 3, 0.00, 0.00, 5.00, 21.00, 441.00),
    (N'4791001000202', 3, 10.00, 156.00, 5.00, 70.20, 1474.20),
    (N'4791001000226', 2, 0.00, 0.00, 5.00, 9.50, 199.50)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -15, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 927, @Day), 3, N'Mary Johnson', 1910.00, 0.00, 95.50, 2005.50, N'Cash', 2050.00, 44.50);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000110', 2, 0.00, 0.00, 5.00, 20.00, 420.00),
    (N'123456789020', 3, 0.00, 0.00, 5.00, 4.50, 94.50),
    (N'4791001000141', 4, 0.00, 0.00, 5.00, 64.00, 1344.00),
    (N'4791001000103', 1, 0.00, 0.00, 5.00, 7.00, 147.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -15, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 967, @Day), 3, N'Mary Johnson', 945.00, 49.50, 44.78, 940.28, N'Cash', 1050.00, 109.72);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000073', 3, 10.00, 49.50, 5.00, 22.28, 467.78),
    (N'8901234567890', 1, 0.00, 0.00, 5.00, 22.50, 472.50)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -14, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 520, @Day), 2, N'John Smith', 325.00, 12.00, 15.65, 328.65, N'Cash', 450.00, 121.35);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'8903334455667', 3, 5.00, 12.00, 5.00, 11.40, 239.40),
    (N'4791001000189', 1, 0.00, 0.00, 5.00, 4.25, 89.25)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -14, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 872, @Day), 2, N'John Smith', 1520.00, 56.00, 73.20, 1537.20, N'Cash', 1550.00, 12.80);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000141', 3, 0.00, 0.00, 5.00, 48.00, 1008.00),
    (N'4791001000103', 4, 10.00, 56.00, 5.00, 25.20, 529.20)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -13, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 1086, @Day), 4, N'Robert Wilson', 930.00, 12.00, 45.90, 963.90, N'Cash', 1000.00, 36.10);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000127', 1, 0.00, 0.00, 5.00, 22.50, 472.50),
    (N'4791001000042', 3, 5.00, 12.00, 5.00, 11.40, 239.40),
    (N'8903334455667', 3, 0.00, 0.00, 5.00, 12.00, 252.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -13, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 1155, @Day), 7, N'Sarah Davis', 480.00, 0.00, 24.00, 504.00, N'Card', 504.00, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789021', 3, 0.00, 0.00, 5.00, 9.00, 189.00),
    (N'4791001000158', 1, 0.00, 0.00, 5.00, 15.00, 315.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -12, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 789, @Day), 4, N'Robert Wilson', 730.00, 28.00, 35.10, 737.10, N'Cash', 750.00, 12.90);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000103', 2, 10.00, 28.00, 5.00, 12.60, 264.60),
    (N'8901234567890', 1, 0.00, 0.00, 5.00, 22.50, 472.50)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -12, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 963, @Day), 2, N'John Smith', 570.00, 7.50, 28.13, 590.63, N'Card', 590.63, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789016', 3, 10.00, 7.50, 5.00, 3.38, 70.88),
    (N'4791001000073', 3, 0.00, 0.00, 5.00, 24.75, 519.75)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -11, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 586, @Day), 3, N'Mary Johnson', 890.00, 11.00, 43.95, 922.95, N'Cash', 950.00, 27.05);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'8903334455667', 4, 0.00, 0.00, 5.00, 16.00, 336.00),
    (N'8902223344556', 2, 0.00, 0.00, 5.00, 6.00, 126.00),
    (N'123456789019', 1, 10.00, 11.00, 5.00, 4.95, 103.95),
    (N'4791001000189', 4, 0.00, 0.00, 5.00, 17.00, 357.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -11, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 1065, @Day), 4, N'Robert Wilson', 1815.00, 3.00, 90.60, 1902.60, N'Card', 1902.60, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'8903334455667', 1, 0.00, 0.00, 5.00, 4.00, 84.00),
    (N'123456789020', 1, 10.00, 3.00, 5.00, 1.35, 28.35),
    (N'8901234567890', 3, 0.00, 0.00, 5.00, 67.50, 1417.50),
    (N'123456789016', 3, 0.00, 0.00, 5.00, 3.75, 78.75),
    (N'4791001000134', 1, 0.00, 0.00, 5.00, 14.00, 294.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -10, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 573, @Day), 2, N'John Smith', 1685.00, 33.00, 82.60, 1734.60, N'Cash', 1950.00, 215.40);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000141', 4, 0.00, 0.00, 5.00, 64.00, 1344.00),
    (N'4791001000073', 2, 10.00, 33.00, 5.00, 14.85, 311.85),
    (N'123456789016', 3, 0.00, 0.00, 5.00, 3.75, 78.75)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -10, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 1020, @Day), 7, N'Sarah Davis', 2480.00, 84.00, 119.80, 2515.80, N'Cash', 2650.00, 134.20);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000202', 2, 5.00, 52.00, 5.00, 49.40, 1037.40),
    (N'4791001000141', 2, 5.00, 32.00, 5.00, 30.40, 638.40),
    (N'4791001000110', 1, 0.00, 0.00, 5.00, 10.00, 210.00),
    (N'123456789021', 4, 0.00, 0.00, 5.00, 12.00, 252.00),
    (N'123456789018', 2, 0.00, 0.00, 5.00, 18.00, 378.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -10, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-003', DATEADD(MINUTE, 1148, @Day), 3, N'Mary Johnson', 550.00, 55.00, 24.75, 519.75, N'Cash', 550.00, 30.25);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789012', 2, 10.00, 13.00, 5.00, 5.85, 122.85),
    (N'4791001000103', 3, 10.00, 42.00, 5.00, 18.90, 396.90)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -9, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 851, @Day), 7, N'Sarah Davis', 705.00, 30.00, 33.76, 708.76, N'Cash', 750.00, 41.24);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000073', 2, 5.00, 16.50, 5.00, 15.68, 329.18),
    (N'123456789015', 3, 10.00, 13.50, 5.00, 6.08, 127.58),
    (N'123456789014', 3, 0.00, 0.00, 5.00, 12.00, 252.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -9, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 860, @Day), 3, N'Mary Johnson', 880.00, 30.00, 42.50, 892.50, N'Cash', 900.00, 7.50);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789021', 2, 5.00, 6.00, 5.00, 5.70, 119.70),
    (N'4791001000103', 2, 0.00, 0.00, 5.00, 14.00, 294.00),
    (N'8901111222333', 4, 5.00, 24.00, 5.00, 22.80, 478.80)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -8, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 710, @Day), 3, N'Mary Johnson', 520.00, 0.00, 26.00, 546.00, N'Cash', 550.00, 4.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789017', 2, 0.00, 0.00, 5.00, 3.50, 73.50),
    (N'8901234567890', 1, 0.00, 0.00, 5.00, 22.50, 472.50)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -8, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 901, @Day), 2, N'John Smith', 885.00, 1.25, 44.19, 927.94, N'Cash', 950.00, 22.06);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789021', 2, 0.00, 0.00, 5.00, 6.00, 126.00),
    (N'123456789018', 1, 0.00, 0.00, 5.00, 9.00, 189.00),
    (N'4791001000103', 4, 0.00, 0.00, 5.00, 28.00, 588.00),
    (N'123456789016', 1, 5.00, 1.25, 5.00, 1.19, 24.94)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -7, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 997, @Day), 2, N'John Smith', 1125.00, 18.00, 55.35, 1162.35, N'Card', 1162.35, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000066', 2, 0.00, 0.00, 5.00, 18.00, 378.00),
    (N'123456789015', 4, 10.00, 18.00, 5.00, 8.10, 170.10),
    (N'4791001000103', 3, 0.00, 0.00, 5.00, 21.00, 441.00),
    (N'4791001000073', 1, 0.00, 0.00, 5.00, 8.25, 173.25)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -6, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 595, @Day), 4, N'Robert Wilson', 1760.00, 34.75, 86.26, 1811.51, N'Cash', 1850.00, 38.49);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000189', 3, 5.00, 12.75, 5.00, 12.11, 254.36),
    (N'4791001000141', 3, 0.00, 0.00, 5.00, 48.00, 1008.00),
    (N'123456789019', 4, 5.00, 22.00, 5.00, 20.90, 438.90),
    (N'123456789017', 3, 0.00, 0.00, 5.00, 5.25, 110.25)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -6, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 955, @Day), 3, N'Mary Johnson', 1860.00, 64.00, 89.80, 1885.80, N'Cash', 2100.00, 214.20);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000189', 4, 0.00, 0.00, 5.00, 17.00, 357.00),
    (N'4791001000202', 2, 5.00, 52.00, 5.00, 49.40, 1037.40),
    (N'8901111222333', 2, 5.00, 12.00, 5.00, 11.40, 239.40),
    (N'8903334455667', 3, 0.00, 0.00, 5.00, 12.00, 252.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -5, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 608, @Day), 4, N'Robert Wilson', 870.00, 56.00, 40.70, 854.70, N'Cash', 900.00, 45.30);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000103', 2, 0.00, 0.00, 5.00, 14.00, 294.00),
    (N'4791001000134', 2, 10.00, 56.00, 5.00, 25.20, 529.20),
    (N'123456789020', 1, 0.00, 0.00, 5.00, 1.50, 31.50)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -4, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 497, @Day), 7, N'Sarah Davis', 2670.00, 53.00, 130.85, 2747.85, N'Cash', 2850.00, 102.15);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789012', 4, 0.00, 0.00, 5.00, 13.00, 273.00),
    (N'4791001000103', 1, 5.00, 7.00, 5.00, 6.65, 139.65),
    (N'4791001000158', 2, 5.00, 30.00, 5.00, 28.50, 598.50),
    (N'8901234567890', 3, 0.00, 0.00, 5.00, 67.50, 1417.50),
    (N'4791001000141', 1, 5.00, 16.00, 5.00, 15.20, 319.20)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -4, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 740, @Day), 3, N'Mary Johnson', 2170.00, 40.00, 106.50, 2236.50, N'Cash', 2300.00, 63.50);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000110', 4, 5.00, 40.00, 5.00, 38.00, 798.00),
    (N'4791001000134', 3, 0.00, 0.00, 5.00, 42.00, 882.00),
    (N'4791001000127', 1, 0.00, 0.00, 5.00, 22.50, 472.50),
    (N'8903334455667', 1, 0.00, 0.00, 5.00, 4.00, 84.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -4, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-003', DATEADD(MINUTE, 1123, @Day), 7, N'Sarah Davis', 1580.00, 98.00, 74.10, 1556.10, N'Cash', 1600.00, 43.90);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000127', 2, 10.00, 90.00, 5.00, 40.50, 850.50),
    (N'4791001000134', 1, 0.00, 0.00, 5.00, 14.00, 294.00),
    (N'8901111222333', 2, 0.00, 0.00, 5.00, 12.00, 252.00),
    (N'123456789014', 2, 5.00, 8.00, 5.00, 7.60, 159.60)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -3, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 997, @Day), 3, N'Mary Johnson', 1280.00, 60.00, 61.00, 1281.00, N'Cash', 1300.00, 19.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'123456789014', 2, 0.00, 0.00, 5.00, 8.00, 168.00),
    (N'4791001000110', 1, 0.00, 0.00, 5.00, 10.00, 210.00),
    (N'8903334455667', 4, 0.00, 0.00, 5.00, 16.00, 336.00),
    (N'4791001000158', 2, 10.00, 60.00, 5.00, 27.00, 567.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -3, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-002', DATEADD(MINUTE, 1055, @Day), 7, N'Sarah Davis', 2520.00, 90.00, 121.51, 2551.51, N'Card', 2551.51, 0.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'8901234567890', 3, 5.00, 67.50, 5.00, 64.13, 1346.63),
    (N'8901111222333', 3, 0.00, 0.00, 5.00, 18.00, 378.00),
    (N'4791001000127', 1, 5.00, 22.50, 5.00, 21.38, 448.88),
    (N'4791001000066', 2, 0.00, 0.00, 5.00, 18.00, 378.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -3, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-003', DATEADD(MINUTE, 1081, @Day), 4, N'Robert Wilson', 965.00, 25.00, 47.00, 987.00, N'Cash', 1000.00, 13.00);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000226', 3, 0.00, 0.00, 5.00, 14.25, 299.25),
    (N'4791001000189', 4, 0.00, 0.00, 5.00, 17.00, 357.00),
    (N'4791001000042', 2, 10.00, 16.00, 5.00, 7.20, 151.20),
    (N'123456789018', 1, 5.00, 9.00, 5.00, 8.55, 179.55)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -2, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 723, @Day), 4, N'Robert Wilson', 3375.00, 16.50, 167.93, 3526.43, N'Cash', 3600.00, 73.57);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000127', 3, 0.00, 0.00, 5.00, 67.50, 1417.50),
    (N'123456789014', 3, 0.00, 0.00, 5.00, 12.00, 252.00),
    (N'4791001000073', 1, 10.00, 16.50, 5.00, 7.43, 155.93),
    (N'8901234567890', 2, 0.00, 0.00, 5.00, 45.00, 945.00),
    (N'4791001000066', 4, 0.00, 0.00, 5.00, 36.00, 756.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

SET @Day = CAST(CAST(DATEADD(DAY, -1, GETDATE()) AS DATE) AS DATETIME);
INSERT INTO dbo.Sales (InvoiceNumber, SaleDate, CashierId, CashierName, Subtotal, DiscountAmount, TaxAmount, GrandTotal, PaymentMethod, AmountPaid, ChangeAmount)
VALUES (N'INV-' + CONVERT(CHAR(8), @Day, 112) + N'-001', DATEADD(MINUTE, 822, @Day), 3, N'Mary Johnson', 2555.00, 72.00, 124.15, 2607.15, N'Cash', 2650.00, 42.85);
SET @SaleId = SCOPE_IDENTITY();
INSERT INTO dbo.SaleItems (SaleId, ProductId, ProductName, Barcode, Quantity, UnitPrice, DiscountPercent, Discount, TaxPercent, Tax, LineTotal)
SELECT @SaleId, p.ProductId, p.ProductName, p.Barcode, v.Qty, p.SellingPrice, v.DiscPct, v.Disc, v.TaxPct, v.Tax, v.Line
FROM (VALUES
    (N'4791001000073', 4, 0.00, 0.00, 5.00, 33.00, 693.00),
    (N'123456789016', 3, 0.00, 0.00, 5.00, 3.75, 78.75),
    (N'123456789018', 4, 10.00, 72.00, 5.00, 32.40, 680.40),
    (N'4791001000202', 2, 0.00, 0.00, 5.00, 52.00, 1092.00),
    (N'123456789020', 2, 0.00, 0.00, 5.00, 3.00, 63.00)
) AS v (Barcode, Qty, DiscPct, Disc, TaxPct, Tax, Line)
INNER JOIN dbo.Products AS p ON p.Barcode = v.Barcode;

GO

/* ------------------------------------------------------------ verification */
SELECT N'Categories' AS TableName, COUNT(*) AS [TotalRows] FROM dbo.Categories
UNION ALL SELECT N'Users',     COUNT(*) FROM dbo.Users
UNION ALL SELECT N'Products',  COUNT(*) FROM dbo.Products
UNION ALL SELECT N'Sales',     COUNT(*) FROM dbo.Sales
UNION ALL SELECT N'SaleItems', COUNT(*) FROM dbo.SaleItems;
GO

PRINT N'GroceryBillingDB created successfully.';
PRINT N'Login:  admin / Admin@123   (Administrator)';
PRINT N'Login:  cashier1 / Cashier@123   (Cashier)';
GO
