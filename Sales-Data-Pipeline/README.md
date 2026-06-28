# Enterprise Sales Data Pipeline on Microsoft Azure

A production-ready, fully automated end-to-end ELT/ETL data engineering project implementing a hub-and-spoke Medallion architecture on Microsoft Azure. This project demonstrates best practices in data ingestion, data quality validation, transformation, stored procedure execution, incremental loading, infrastructure as code, and business intelligence reporting.

---

## 1. Project Overview & Business Scenario

### Scenario
An enterprise retail brand with multiple store locations uploads daily sales transaction CSV files to a centralized cloud location. The objective is to design and implement a secure, scalable, and automated data pipeline that:
1. **Ingests** daily CSV files from various retail stores.
2. **Validates** data quality (detects invalid dates, null identifiers, negative quantities, math discrepancies).
3. **Isolates** bad records in an `error/` directory and logs errors in the database for data quality auditing.
4. **Transforms** and standardizes valid records (trimming whitespace, parsing date values, formatting strings).
5. **Loads** clean records into a Dimensional Model (Star Schema) in an Azure SQL Database.
6. **Processes incrementally** utilizing metadata and watermark-based tracking to optimize computing costs.
7. **Reports** sales insights, KPIs, and regional trends via a Power BI executive dashboard.

### Architecture Diagram
```mermaid
graph TD
    A[Daily Store CSVs] -->|Managed Identity Upload| B[ADLS Gen2: raw folder]
    B -->|Ingest & Validate| C{Azure Data Factory Pipeline}
    C -->|Invalid Records| D[ADLS Gen2: error folder]
    C -->|Valid Records| E[ADF Mapping Data Flow]
    E -->|Clean & Standardize| F[ADLS Gen2: processed folder]
    F -->|Copy Activity| G[Azure SQL Database: StgSales]
    G -->|Stored Procedure Merge| H[(DimCustomer / DimProduct / DimStore)]
    G -->|Stored Procedure Merge| I[(FactSales Table)]
    I -->|Atomically Updates| J[(WatermarkTable)]
    F -->|Archive File| K[ADLS Gen2: archive folder]
    I -->|Import Model| L[Power BI Sales Dashboard]
    
    style B fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style D fill:#ffebee,stroke:#c62828,stroke-width:2px
    style F fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style I fill:#fff8e1,stroke:#f57f17,stroke-width:2px
    style L fill:#fffde7,stroke:#fbc02d,stroke-width:2px
```

---

## 2. Technology Stack & Azure Services

*   **Azure Data Lake Storage Gen2 (ADLS Gen2)**: Acts as our cloud data lake. Leverages Hierarchical Namespaces for folder organization, separating files into `raw`, `processed`, `archive`, and `error` directories.
*   **Azure Data Factory (ADF)**: Orchestrates the workflow utilizing parameterized pipelines, metadata checks, dynamic datasets, Mapping Data Flows (for validation and transformations), and SQL Stored Procedures.
*   **Azure SQL Database**: Hosts the target data warehouse containing staging, dimension, and fact tables (Star Schema) built for optimized analytical reporting.
*   **Azure Key Vault**: Stores and manages secret credentials, such as the Azure SQL database connection string, accessed dynamically by ADF using Managed Service Identities (MSI).
*   **Azure Bicep**: Infrastructure as Code (IaC) tool utilized to declare and automatically deploy all Azure resources using a modular template.
*   **Power BI**: Serves as the presentation layer to render sales metrics, performance trends, and regional performance.

---

## 3. Directory Structure

```
Sales-Data-Pipeline/
│
├── data/                         # Sample datasets
│   ├── generate_data.py          # Python script to generate realistic stores sales
│   └── sales_*.csv               # Sample sales store files
│
├── bicep/                        # Infrastructure as Code (IaC)
│   ├── main.bicep                # Complete Azure resources deployment Bicep script
│   └── parameters.json           # Resource configuration values
│
├── sql/                          # Database schemas and DWH objects
│   ├── 01_ddl_tables.sql         # Creation of Fact and Dim tables, PKs, FKs, Indexes
│   ├── 02_watermark_setup.sql    # Watermark tracking table and logic
│   └── 03_stored_procedures.sql  # Merge stored procedure and logging
│
├── adf/                          # Azure Data Factory components
│   ├── linkedService/            # Parameterized connection adapters
│   ├── dataset/                  # Parameterized dataset adapters
│   ├── dataflow/                 # Mapping Data Flow for validation and transformation
│   └── pipeline/                 # Ingestion and incremental load pipelines
│
├── powerbi/                      # Power BI resources
│   └── sales_dashboard_spec.md   # Data model configuration and DAX measures
│
├── docs/                         # Additional documentation
│   └── data_dictionary.md        # Detailed schema descriptions
│
└── README.md                     # Project main manual
```

---

## 4. Setup & Deployment Instructions

### Prerequisites
1. An active Azure Subscription.
2. [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) installed.
3. Python 3.x installed (for generating sample datasets).

### Step 1: Deploy Azure Resources using Bicep
1. Login to Azure CLI:
   ```bash
   az login
   ```
2. Create a Resource Group:
   ```bash
   az group create --name SalesDataPipeline-RG --location eastus
   ```
3. Deploy the Bicep template (specify database password during prompt):
   ```bash
   az deployment group create \
     --resource-group SalesDataPipeline-RG \
     --template-file bicep/main.bicep \
     --parameters bicep/parameters.json
   ```

### Step 2: Generate and Upload Sample Data
1. Generate the CSV files locally:
   ```bash
   cd data
   python generate_data.py
   ```
2. Upload the generated CSV files to the `sales-data` container in the `raw/` directory in the newly created ADLS Gen2 storage account (this can be done via Azure Storage Explorer, Azure Portal, or Azure CLI).

### Step 3: Decompose SQL Scripts
Connect to the Azure SQL Database (using SSMS, Azure Data Studio, or Portal Query Editor) and execute the scripts in order:
1. Run [01_ddl_tables.sql](file:///sql/01_ddl_tables.sql) to build DWH tables.
2. Run [02_watermark_setup.sql](file:///sql/02_watermark_setup.sql) to seed watermark properties.
3. Run [03_stored_procedures.sql](file:///sql/03_stored_procedures.sql) to define stored procedures.

### Step 4: Import ADF Assets
1. Link your Azure Data Factory to a Git Repository or import the JSON templates directly.
2. Deploy Linked Services, Datasets, Data Flows, and Pipelines in the `adf/` directory.
3. Configure Global Parameters or update Linked Service default values to point to your deployed Storage account and Key Vault.

---

## 5. Pipeline Logic & Data Validation Rules

### Data Validation (Mapping Data Flow)
Our Mapping Data Flow (`DF_Validate_Transform_Sales`) enforces strict data quality rules:
- **Null Checks**: Orders, Customers, and Products must have non-empty IDs.
- **Date Check**: `OrderDate` must form a valid date format (`yyyy-MM-dd`).
- **Bound Checks**: `Quantity` must be strictly positive ($>0$).
- **Value Checks**: `SalesAmount` must be positive ($>0$).

Rows failing any of the rules are instantly routed to the `error/` container in the data lake. Valid rows proceed to formatting.

### Medallion Data Flow Process
1. **Raw**: Raw CSV files arrive in `raw/` folder.
2. **Processed (Silver)**: Clean valid data is saved in `processed/` folder as a clean CSV file.
3. **Staging Database**: ADF copies processed files to `StgSales` staging table.
4. **Gold (DWH)**: Dimension tables (`DimCustomer`, `DimProduct`, `DimStore`) and `FactSales` are updated/merged.
5. **Archiving**: Processed raw files are moved from `raw/` to `archive/` folder and deleted from the raw container.

---

## 6. Incremental Load & Watermark Design

1. The watermark value starts at `1900-01-01 00:00:00`.
2. For each run, the pipeline looks up the maximum processed date (`LKP_Watermark`) in the database.
3. The merge procedure `sp_LoadFactAndDimSales` evaluates transaction timestamps, updates target tables, sets the `WatermarkValue` to the max transaction `OrderDate` in the processed file, and resets the staging table.
4. This ensures that even if older files are re-uploaded, only new transactions are committed, preventing duplicates and ensuring data consistency.

---

## 7. Future Production Improvements

1. **CI/CD Integration**: Incorporate Azure DevOps or GitHub Actions pipelines to deploy ARM templates and SQL scripts automatically across dev, staging, and production environments.
2. **Databricks Migration**: For larger datasets (billions of rows), migrate Mapping Data Flows to PySpark notebooks running on Azure Databricks to leverage high-performance compute clusters.
3. **Advanced Alerting**: Configure Azure Monitor alerts and Logic Apps to send real-time Microsoft Teams or email notifications upon pipeline execution failure.
4. **SCD Type 2**: Implement Slowly Changing Dimensions (SCD Type 2) on the `DimProduct` table to retain historical product unit prices over time.
