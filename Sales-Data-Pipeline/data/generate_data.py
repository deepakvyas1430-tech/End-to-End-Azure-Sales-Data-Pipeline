import os
import csv
import random
from datetime import datetime, timedelta

def generate_datasets(output_dir=".", num_files=5):
    os.makedirs(output_dir, exist_ok=True)
    
    # Store configurations
    stores = [
        {"name": "Store_Alpha", "region": "North"},
        {"name": "Store_Beta", "region": "South"},
        {"name": "Store_Gamma", "region": "East"},
        {"name": "Store_Delta", "region": "West"},
        {"name": "Store_Epsilon", "region": "Central"}
    ]
    
    # Product Catalog
    products = [
        {"id": "PROD001", "name": "Wireless Mouse", "category": "Electronics", "price": 25.00},
        {"id": "PROD002", "name": "Mechanical Keyboard", "category": "Electronics", "price": 85.00},
        {"id": "PROD003", "name": "LED Monitor 27inch", "category": "Electronics", "price": 180.00},
        {"id": "PROD004", "name": "Ergonomic Office Chair", "category": "Furniture", "price": 220.00},
        {"id": "PROD005", "name": "Standing Desk Converter", "category": "Furniture", "price": 150.00},
        {"id": "PROD006", "name": "Running Shoes", "category": "Apparel", "price": 75.00},
        {"id": "PROD007", "name": "Waterproof Backpack", "category": "Apparel", "price": 45.00},
        {"id": "PROD008", "name": "Coffee Maker", "category": "Appliances", "price": 60.00},
        {"id": "PROD009", "name": "Blender Smoothy", "category": "Appliances", "price": 40.00},
        {"id": "PROD010", "name": "Air Purifier HEPA", "category": "Appliances", "price": 120.00}
    ]
    
    # Customer Catalog
    customers = [
        {"id": "CUST101", "name": "John Doe"},
        {"id": "CUST102", "name": "Jane Smith"},
        {"id": "CUST103", "name": "Robert Johnson"},
        {"id": "CUST104", "name": "Emily Davis"},
        {"id": "CUST105", "name": "Michael Miller"},
        {"id": "CUST106", "name": "Sarah Wilson"},
        {"id": "CUST107", "name": "David Anderson"},
        {"id": "CUST108", "name": "Jessica Taylor"},
        {"id": "CUST109", "name": "James Thomas"},
        {"id": "CUST110", "name": "Barbara Jackson"}
    ]
    
    payment_methods = ["Credit Card", "Debit Card", "PayPal", "Cash"]
    
    base_date = datetime(2026, 6, 20)
    
    headers = [
        "OrderID", "OrderDate", "CustomerID", "CustomerName", 
        "ProductID", "ProductName", "Category", "Quantity", 
        "UnitPrice", "Discount", "SalesAmount", "Store", "Region", "PaymentMethod"
    ]
    
    # Generate 5 files, one for each store
    for i in range(num_files):
        store = stores[i]
        file_date = base_date + timedelta(days=i)
        date_str = file_date.strftime("%Y%m%d")
        filename = f"sales_{store['name'].lower()}_{date_str}.csv"
        filepath = os.path.join(output_dir, filename)
        
        rows = []
        order_counter = 1000 + (i * 100)
        
        # Generate 25 records per store file
        for j in range(25):
            order_counter += 1
            order_id = f"ORD-{date_str}-{order_counter}"
            order_date = file_date.strftime("%Y-%m-%d")
            
            customer = random.choice(customers)
            product = random.choice(products)
            
            qty = random.randint(1, 10)
            unit_price = product["price"]
            discount = round(random.choice([0.0, 0.05, 0.10, 0.15]), 2)
            
            # Standard calculation
            sales_amount = round(qty * unit_price * (1 - discount), 2)
            
            # Introduce intentional data quality issues for pipeline testing in specific files
            is_anomaly = False
            
            # File 0: Introduce duplicate OrderID
            if i == 0 and j == 10:
                # Duplicate of the previous row
                order_id = rows[-1][0]
                is_anomaly = True
                
            # File 1: Introduce null value in CustomerID and ProductName
            elif i == 1 and j == 5:
                customer = {"id": "", "name": "Jane Smith"}
                is_anomaly = True
            elif i == 1 and j == 12:
                product = {"id": "PROD008", "name": "", "category": "Appliances", "price": 60.00}
                is_anomaly = True
                
            # File 2: Introduce negative Quantity
            elif i == 2 and j == 8:
                qty = -3
                sales_amount = round(qty * unit_price * (1 - discount), 2)
                is_anomaly = True
                
            # File 3: Introduce invalid date format
            elif i == 3 and j == 15:
                order_date = "2026/13/45" # Invalid date
                is_anomaly = True
                
            # File 4: Introduce mismatching SalesAmount (incorrect math) or negative sales amount
            elif i == 4 and j == 20:
                sales_amount = -150.00
                is_anomaly = True
            elif i == 4 and j == 22:
                sales_amount = 9999.99 # Outliers/mismatch
                is_anomaly = True
            
            row = [
                order_id,
                order_date,
                customer["id"],
                customer["name"],
                product["id"],
                product["name"],
                product["category"],
                qty,
                unit_price,
                discount,
                sales_amount,
                store["name"],
                store["region"],
                random.choice(payment_methods)
            ]
            rows.append(row)
            
        with open(filepath, mode="w", newline="", encoding="utf-8") as f:
            writer = csv.writer(f)
            writer.writerow(headers)
            writer.writerows(rows)
            
        print(f"Generated {filepath} with {len(rows)} records.")

if __name__ == "__main__":
    generate_datasets(output_dir=".", num_files=5)
