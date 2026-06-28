-- 01_ddl_tables.sql
-- Sales Data Pipeline Dimensional Model Schema
-- Author: Senior Azure Data Engineer

-- Create Schema if needed (default is dbo)
-- Drop tables if they exist (for clean deployment)
IF OBJECT_ID('dbo.FactSales', 'U') IS NOT NULL DROP TABLE dbo.FactSales;
IF OBJECT_ID('dbo.DimCustomer', 'U') IS NOT NULL DROP TABLE dbo.DimCustomer;
IF OBJECT_ID('dbo.DimProduct', 'U') IS NOT NULL DROP TABLE dbo.DimProduct;
IF OBJECT_ID('dbo.DimStore', 'U') IS NOT NULL DROP TABLE dbo.DimStore;
IF OBJECT_ID('dbo.StgSales', 'U') IS NOT NULL DROP TABLE dbo.StgSales;
IF OBJECT_ID('dbo.PipelineErrorLog', 'U') IS NOT NULL DROP TABLE dbo.PipelineErrorLog;

-- 1. DimCustomer Table
CREATE TABLE dbo.DimCustomer (
    CustomerKey INT IDENTITY(1,1) CONSTRAINT PK_DimCustomer PRIMARY KEY,
    CustomerID VARCHAR(50) NOT NULL,
    CustomerName VARCHAR(255) NOT NULL,
    InsertDate DATETIME DEFAULT GETDATE(),
    UpdateDate DATETIME DEFAULT GETDATE()
);

-- Unique Index on CustomerID for upserts
CREATE UNIQUE INDEX UIX_DimCustomer_CustomerID ON dbo.DimCustomer (CustomerID);

-- 2. DimProduct Table
CREATE TABLE dbo.DimProduct (
    ProductKey INT IDENTITY(1,1) CONSTRAINT PK_DimProduct PRIMARY KEY,
    ProductID VARCHAR(50) NOT NULL,
    ProductName VARCHAR(255) NOT NULL,
    Category VARCHAR(100) NULL,
    UnitPrice DECIMAL(10,2) NOT NULL,
    InsertDate DATETIME DEFAULT GETDATE(),
    UpdateDate DATETIME DEFAULT GETDATE()
);

-- Unique Index on ProductID for upserts
CREATE UNIQUE INDEX UIX_DimProduct_ProductID ON dbo.DimProduct (ProductID);

-- 3. DimStore Table
CREATE TABLE dbo.DimStore (
    StoreKey INT IDENTITY(1,1) CONSTRAINT PK_DimStore PRIMARY KEY,
    StoreName VARCHAR(100) NOT NULL,
    Region VARCHAR(100) NULL,
    InsertDate DATETIME DEFAULT GETDATE(),
    UpdateDate DATETIME DEFAULT GETDATE()
);

-- Unique Index on StoreName for upserts
CREATE UNIQUE INDEX UIX_DimStore_StoreName ON dbo.DimStore (StoreName);

-- 4. FactSales Table
CREATE TABLE dbo.FactSales (
    SalesKey BIGINT IDENTITY(1,1) CONSTRAINT PK_FactSales PRIMARY KEY,
    OrderID VARCHAR(100) NOT NULL,
    OrderDate DATE NOT NULL,
    CustomerKey INT NOT NULL CONSTRAINT FK_FactSales_DimCustomer FOREIGN KEY REFERENCES dbo.DimCustomer(CustomerKey),
    ProductKey INT NOT NULL CONSTRAINT FK_FactSales_DimProduct FOREIGN KEY REFERENCES dbo.DimProduct(ProductKey),
    StoreKey INT NOT NULL CONSTRAINT FK_FactSales_DimStore FOREIGN KEY REFERENCES dbo.DimStore(StoreKey),
    Quantity INT NOT NULL,
    UnitPrice DECIMAL(10,2) NOT NULL,
    Discount DECIMAL(5,2) DEFAULT 0.00,
    SalesAmount DECIMAL(12,2) NOT NULL,
    PaymentMethod VARCHAR(50) NULL,
    LoadDate DATETIME DEFAULT GETDATE(),
    SourceFile VARCHAR(255) NOT NULL
);

-- Indexing for analytical query performance (Power BI reporting)
CREATE INDEX IX_FactSales_OrderDate ON dbo.FactSales (OrderDate);
CREATE INDEX IX_FactSales_CustomerKey ON dbo.FactSales (CustomerKey);
CREATE INDEX IX_FactSales_ProductKey ON dbo.FactSales (ProductKey);
CREATE INDEX IX_FactSales_StoreKey ON dbo.FactSales (StoreKey);
CREATE UNIQUE INDEX UIX_FactSales_OrderID_ProductID ON dbo.FactSales (OrderID, ProductKey);

-- 5. StgSales Table (Staging Table for Raw File Ingestion)
CREATE TABLE dbo.StgSales (
    OrderID VARCHAR(100) NULL,
    OrderDate DATE NULL,
    CustomerID VARCHAR(50) NULL,
    CustomerName VARCHAR(255) NULL,
    ProductID VARCHAR(50) NULL,
    ProductName VARCHAR(255) NULL,
    Category VARCHAR(100) NULL,
    Quantity INT NULL,
    UnitPrice DECIMAL(10,2) NULL,
    Discount DECIMAL(5,2) NULL,
    SalesAmount DECIMAL(12,2) NULL,
    Store VARCHAR(100) NULL,
    Region VARCHAR(100) NULL,
    PaymentMethod VARCHAR(50) NULL,
    SourceFile VARCHAR(255) NULL
);

-- 6. PipelineErrorLog Table for In-database Error Logging
CREATE TABLE dbo.PipelineErrorLog (
    LogID INT IDENTITY(1,1) CONSTRAINT PK_PipelineErrorLog PRIMARY KEY,
    PipelineName VARCHAR(255) NOT NULL,
    RunID VARCHAR(100) NULL,
    ActivityName VARCHAR(255) NULL,
    ErrorMessage VARCHAR(MAX) NOT NULL,
    ErrorTime DATETIME DEFAULT GETDATE()
);
