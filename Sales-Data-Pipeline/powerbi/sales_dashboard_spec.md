# Power BI Dashboard Specification
## Sales Data Pipeline Project

This document provides the complete specification for building the Power BI dashboard to report sales performance based on the processed SQL Data Warehouse dimensional model.

---

## 1. Data Model Relationships

The data model must be designed as a **Star Schema** with a single direction of filtering (1-to-many from Dimension to Fact) to ensure optimal DAX evaluation speed and correct calculations.

```
+--------------------+            +--------------------+
|    DimCustomer     |            |     DimProduct     |
|--------------------|            |--------------------|
| CustomerKey  (1)   |            | ProductKey   (1)   |
| CustomerID         |            | ProductID          |
| CustomerName       |            | ProductName        |
+---------+----------+            | Category           |
          |                       | UnitPrice          |
          | (1)                   +---------+----------+
          |                                 |
          | (Many)                          | (Many)
+---------v---------------------------------v----------+
|                      FactSales                       |
|------------------------------------------------------|
| SalesKey (PK)                                        |
| OrderID                                              |
| OrderDate -------------(Many)-------> DimDate[Date]  |
| CustomerKey (FK)                                     |
| ProductKey (FK)                                      |
| StoreKey (FK) <--------(Many)-------- DimStore[1]    |
| Quantity                                             |
| UnitPrice                                            |
| Discount                                             |
| SalesAmount                                          |
| PaymentMethod                                        |
+------------------------------------------------------+
```

### Relationship Properties
- **DimCustomer[CustomerKey] (1) $\rightarrow$ FactSales[CustomerKey] ($*$)**
  - Cross filter direction: Single
  - Cardinality: 1 to Many
- **DimProduct[ProductKey] (1) $\rightarrow$ FactSales[ProductKey] ($*$)**
  - Cross filter direction: Single
  - Cardinality: 1 to Many
- **DimStore[StoreKey] (1) $\rightarrow$ FactSales[StoreKey] ($*$)**
  - Cross filter direction: Single
  - Cardinality: 1 to Many
- **DimDate[Date] (1) $\rightarrow$ FactSales[OrderDate] ($*$)** *(Date table generated in DAX)*
  - Cross filter direction: Single
  - Cardinality: 1 to Many

---

## 2. DAX Calculations

Create a dedicated blank table named `_Measures` to house the following DAX calculations.

### Calendar Dimension Table Generation
```dax
DimDate = 
ADDCOLUMNS (
    CALENDAR(MIN(FactSales[OrderDate]), MAX(FactSales[OrderDate])),
    "Year", YEAR([Date]),
    "MonthNo", MONTH([Date]),
    "MonthName", FORMAT([Date], "MMMM"),
    "MonthShort", FORMAT([Date], "MMM"),
    "Quarter", "Q" & FORMAT([Date], "Q"),
    "YearMonth", FORMAT([Date], "YYYY-MM"),
    "DayOfWeek", WEEKDAY([Date]),
    "DayName", FORMAT([Date], "dddd")
)
```

### Key Performance Indicators (KPIs)

#### 1. Total Sales
Calculates the total revenue from sales transactions.
```dax
Total Sales = SUM(FactSales[SalesAmount])
```

#### 2. Total Orders
Counts the unique number of customer transactions.
```dax
Total Orders = DISTINCTCOUNT(FactSales[OrderID])
```

#### 3. Average Order Value (AOV)
Tracks the average spend per transaction.
```dax
Average Order Value = DIVIDE([Total Sales], [Total Orders], 0)
```

#### 4. Total Quantity Sold
Aggregates the physical volume of items purchased.
```dax
Total Quantity = SUM(FactSales[Quantity])
```

### Time Intelligence & Analytics

#### 5. Month-over-Month (MoM) Sales Growth
```dax
Sales Last Month = 
CALCULATE(
    [Total Sales],
    DATEADD(DimDate[Date], -1, MONTH)
)
```
```dax
MoM Sales Growth % = 
DIVIDE(
    [Total Sales] - [Sales Last Month],
    [Sales Last Month],
    0
)
```

#### 6. Year-to-Date (YTD) Sales
```dax
YTD Sales = TOTALYTD([Total Sales], DimDate[Date])
```

---

## 3. Visual Layout Configuration

### Dashboard Theme & Palette
- **Primary Color (Dark Slate)**: `#1F2937` (used for header, titles, card background numbers)
- **Accent Color (Vibrant Gold)**: `#F59E0B` (used for highlighting targets and key metrics)
- **Data Series 1 (Teal/Cyan)**: `#06B6D4` (used for sales bars)
- **Data Series 2 (Soft Blue)**: `#3B82F6` (used for comparison values)
- **Background**: `#F9FAFB` (very light grey for canvas)
- **Font Family**: `Segoe UI` (standard clean font across all elements)

### Canvas Structure (Grid Layout: 16:9)

#### Header Band
- **Title**: "Executive Sales Performance Dashboard" (Left-aligned, 20pt bold, white text on `#1F2937` bar)
- **Slicers**: Region, StoreName, Date Range (Right-aligned, dropdown format)

#### Top Row: KPI Cards
- **Card 1**: **Total Sales**
  - Primary metric: `[Total Sales]` formatted as currency (e.g. `$145.2K`)
  - Sub-label: `MoM Sales Growth %` (color-coded: green for positive, red for negative)
- **Card 2**: **Total Orders**
  - Primary metric: `[Total Orders]` formatted as whole number (e.g. `1,250`)
- **Card 3**: **Average Order Value**
  - Primary metric: `[Average Order Value]` formatted as currency (e.g. `$116.16`)
- **Card 4**: **Quantity Sold**
  - Primary metric: `[Total Quantity]` formatted as whole number (e.g. `4,210`)

#### Middle Row: Trends & Regional Performance
- **Visual 1 (Line Chart - 60% Width)**: **Sales Revenue Trend**
  - X-Axis: `DimDate[YearMonth]`
  - Y-Axis: `[Total Sales]`
  - Trendline: Enabled (dotted, soft grey)
- **Visual 2 (Map or Donut Chart - 40% Width)**: **Sales by Region**
  - Legend: `DimStore[Region]`
  - Values: `[Total Sales]`
  - Format: Show data labels and category percentages.

#### Bottom Row: Detailed Breakdowns
- **Visual 3 (Stacked Bar Chart - 50% Width)**: **Top 5 Products by Sales**
  - Y-Axis: `DimProduct[ProductName]`
  - X-Axis: `[Total Sales]`
  - Filter: Top N = 5 by Sales Amount
- **Visual 4 (Table Visual - 50% Width)**: **Top Customers Leaderboard**
  - Columns: `DimCustomer[CustomerName]`, `[Total Orders]`, `[Total Sales]`
  - Conditional Formatting: Data bars on `[Total Sales]`
  - Filter: Top N = 10 by Sales Amount
