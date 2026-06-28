-- 02_watermark_setup.sql
-- Watermark Table Setup for Incremental Loading
-- Author: Senior Azure Data Engineer

IF OBJECT_ID('dbo.WatermarkTable', 'U') IS NOT NULL DROP TABLE dbo.WatermarkTable;

CREATE TABLE dbo.WatermarkTable (
    TableName VARCHAR(255) NOT NULL CONSTRAINT PK_WatermarkTable PRIMARY KEY,
    WatermarkValue DATETIME NOT NULL,
    LastUpdated DATETIME DEFAULT GETDATE()
);

-- Seed the watermark table for our Sales pipeline.
-- We initialize it with '1900-01-01' so that all initial files are ingested.
INSERT INTO dbo.WatermarkTable (TableName, WatermarkValue, LastUpdated)
VALUES ('FactSales', '1900-01-01 00:00:00.000', GETDATE());
