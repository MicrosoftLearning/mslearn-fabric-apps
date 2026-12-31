-- Creates the sample tables for the "Integrate Fabric data using connectors" lab.
-- Run once in a new warehouse named AdventureWorksConnectors.

CREATE TABLE dbo.ProductInventory (
    ProductID INT NOT NULL,
    productName VARCHAR(100) NOT NULL,
    warehouseLocation VARCHAR(50) NOT NULL,
    quantityOnHand INT NOT NULL
);

-- The primary key is declared for metadata discovery. Fabric Warehouse doesn't enforce uniqueness.
ALTER TABLE dbo.ProductInventory
    ADD CONSTRAINT PK_ProductInventory
    PRIMARY KEY NONCLUSTERED (ProductID) NOT ENFORCED;

INSERT INTO dbo.ProductInventory
    (ProductID, productName, warehouseLocation, quantityOnHand)
VALUES
    (1, 'Road bike', 'Seattle', 12),
    (2, 'Mountain bike', 'Portland', 8),
    (3, 'Touring bike', 'Seattle', 25),
    (4, 'Helmet', 'Portland', 40),
    (5, 'Brake lever', 'Seattle', 6);

CREATE TABLE dbo.Sales (
    SaleID INT NOT NULL,
    Region VARCHAR(50) NOT NULL,
    Amount DECIMAL(12, 2) NOT NULL
);

INSERT INTO dbo.Sales (SaleID, Region, Amount)
VALUES
    (1, 'North', 1200.00),
    (2, 'North', 800.00),
    (3, 'South', 950.00),
    (4, 'South', 650.00),
    (5, 'West', 1500.00),
    (6, 'West', 500.00);

SELECT * FROM dbo.ProductInventory;
SELECT * FROM dbo.Sales;
