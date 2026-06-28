-- 03_stored_procedures.sql
-- Stored Procedures for ETL/ELT Merge Logic and Error Logging
-- Author: Senior Azure Data Engineer

-- 1. Stored Procedure for Pipeline Error Logging
IF OBJECT_ID('dbo.sp_LogPipelineError', 'P') IS NOT NULL DROP PROCEDURE dbo.sp_LogPipelineError;
GO

CREATE PROCEDURE dbo.sp_LogPipelineError
    @PipelineName VARCHAR(255),
    @RunID VARCHAR(100),
    @ActivityName VARCHAR(255),
    @ErrorMessage VARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.PipelineErrorLog (PipelineName, RunID, ActivityName, ErrorMessage, ErrorTime)
    VALUES (@PipelineName, @RunID, @ActivityName, @ErrorMessage, GETDATE());
END;
GO

-- 2. Master Stored Procedure to Load Dimension and Fact Tables
IF OBJECT_ID('dbo.sp_LoadFactAndDimSales', 'P') IS NOT NULL DROP PROCEDURE dbo.sp_LoadFactAndDimSales;
GO

CREATE PROCEDURE dbo.sp_LoadFactAndDimSales
    @PipelineName VARCHAR(255),
    @RunID VARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- A. Upsert into DimCustomer (SCD Type 1 - overwrite name if CustomerID matches)
        MERGE dbo.DimCustomer AS target
        USING (
            SELECT DISTINCT CustomerID, CustomerName 
            FROM dbo.StgSales 
            WHERE CustomerID IS NOT NULL AND CustomerID <> ''
        ) AS source
        ON (target.CustomerID = source.CustomerID)
        WHEN MATCHED AND target.CustomerName <> source.CustomerName THEN
            UPDATE SET 
                target.CustomerName = source.CustomerName, 
                target.UpdateDate = GETDATE()
        WHEN NOT MATCHED THEN
            INSERT (CustomerID, CustomerName, InsertDate, UpdateDate) 
            VALUES (source.CustomerID, source.CustomerName, GETDATE(), GETDATE());

        -- B. Upsert into DimProduct (SCD Type 1 - overwrite details if ProductID matches)
        MERGE dbo.DimProduct AS target
        USING (
            SELECT DISTINCT ProductID, ProductName, Category, UnitPrice 
            FROM dbo.StgSales 
            WHERE ProductID IS NOT NULL AND ProductID <> ''
        ) AS source
        ON (target.ProductID = source.ProductID)
        WHEN MATCHED AND (
            target.ProductName <> source.ProductName OR 
            target.Category <> source.Category OR 
            target.UnitPrice <> source.UnitPrice
        ) THEN
            UPDATE SET 
                target.ProductName = source.ProductName, 
                target.Category = source.Category, 
                target.UnitPrice = source.UnitPrice,
                target.UpdateDate = GETDATE()
        WHEN NOT MATCHED THEN
            INSERT (ProductID, ProductName, Category, UnitPrice, InsertDate, UpdateDate) 
            VALUES (source.ProductID, source.ProductName, source.Category, source.UnitPrice, GETDATE(), GETDATE());

        -- C. Upsert into DimStore
        MERGE dbo.DimStore AS target
        USING (
            SELECT DISTINCT Store, Region 
            FROM dbo.StgSales 
            WHERE Store IS NOT NULL AND Store <> ''
        ) AS source
        ON (target.StoreName = source.Store)
        WHEN MATCHED AND target.Region <> source.Region THEN
            UPDATE SET 
                target.Region = source.Region, 
                target.UpdateDate = GETDATE()
        WHEN NOT MATCHED THEN
            INSERT (StoreName, Region, InsertDate, UpdateDate) 
            VALUES (source.Store, source.Region, GETDATE(), GETDATE());

        -- D. Merge into FactSales (using OrderID and ProductKey as composite unique identifier)
        MERGE dbo.FactSales AS target
        USING (
            SELECT 
                s.OrderID,
                s.OrderDate,
                c.CustomerKey,
                p.ProductKey,
                st.StoreKey,
                s.Quantity,
                s.UnitPrice,
                s.Discount,
                s.SalesAmount,
                s.PaymentMethod,
                s.SourceFile
            FROM dbo.StgSales s
            INNER JOIN dbo.DimCustomer c ON s.CustomerID = c.CustomerID
            INNER JOIN dbo.DimProduct p ON s.ProductID = p.ProductID
            INNER JOIN dbo.DimStore st ON s.Store = st.StoreName
        ) AS source
        ON (target.OrderID = source.OrderID AND target.ProductKey = source.ProductKey)
        WHEN MATCHED THEN
            UPDATE SET 
                target.Quantity = source.Quantity,
                target.UnitPrice = source.UnitPrice,
                target.Discount = source.Discount,
                target.SalesAmount = source.SalesAmount,
                target.PaymentMethod = source.PaymentMethod,
                target.LoadDate = GETDATE(),
                target.SourceFile = source.SourceFile
        WHEN NOT MATCHED THEN
            INSERT (OrderID, OrderDate, CustomerKey, ProductKey, StoreKey, Quantity, UnitPrice, Discount, SalesAmount, PaymentMethod, LoadDate, SourceFile)
            VALUES (
                source.OrderID, 
                source.OrderDate, 
                source.CustomerKey, 
                source.ProductKey, 
                source.StoreKey, 
                source.Quantity, 
                source.UnitPrice, 
                source.Discount, 
                source.SalesAmount, 
                source.PaymentMethod, 
                GETDATE(), 
                source.SourceFile
            );

        -- E. Update Watermark value to the maximum OrderDate processed
        DECLARE @NewWatermark DATETIME;
        SELECT @NewWatermark = MAX(CAST(OrderDate AS DATETIME)) FROM dbo.StgSales;
        
        IF @NewWatermark IS NOT NULL
        BEGIN
            -- Get current watermark
            DECLARE @CurrentWatermark DATETIME;
            SELECT @CurrentWatermark = WatermarkValue FROM dbo.WatermarkTable WHERE TableName = 'FactSales';
            
            -- Only update if new watermark is greater
            IF @NewWatermark > @CurrentWatermark
            BEGIN
                UPDATE dbo.WatermarkTable
                SET WatermarkValue = @NewWatermark,
                    LastUpdated = GETDATE()
                WHERE TableName = 'FactSales';
            END
        END

        -- F. Truncate staging table so it is clean for subsequent runs
        TRUNCATE TABLE dbo.StgSales;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        
        -- Log the error to database log table
        DECLARE @ErrMsg VARCHAR(MAX) = ERROR_MESSAGE();
        EXEC dbo.sp_LogPipelineError 
            @PipelineName = @PipelineName, 
            @RunID = @RunID, 
            @ActivityName = 'sp_LoadFactAndDimSales', 
            @ErrorMessage = @ErrMsg;
            
        -- Re-throw error to fail ADF pipeline activity
        THROW;
    END CATCH
END;
GO
